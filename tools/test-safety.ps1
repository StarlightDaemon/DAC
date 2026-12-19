#Requires -Version 7.0
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Installer,[Parameter(Mandatory)][string]$Archive)
. (Join-Path $PSScriptRoot 'Safety.Common.ps1')
$checks=[Collections.Generic.List[string]]::new()
$fixture=Join-Path ([IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../out/private/safety-tests'))) ([Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($fixture)
function Check([bool]$Condition,[string]$Name) { if (!$Condition) {throw "Safety fixture failed: $Name"}; $checks.Add($Name) }
function Reject([scriptblock]$Action,[string]$Name) { $rejected=$false; try { $null=& $Action } catch {$rejected=$true}; Check $rejected $Name }
$receipt=Assert-SafetyArtifact $Installer $Archive
Check ($receipt.files.Count -eq $script:SafetyIdentity.payloadFiles) 'canonical artifact and complete package accepted without execution'
foreach ($path in @('relative.exe','\\server\share\file','C:\file:stream','\\?\C:\file')) { Reject {Resolve-SafetyPath $path} 'nonlocal or ambiguous path rejected' }
Check (@(Get-SafetyFileInventory (Join-Path $fixture 'missing')).Count -eq 0) 'missing installation is normal'
$copy=Join-Path $fixture $script:SafetyIdentity.setupName
Copy-Item -LiteralPath $Installer -Destination $copy
foreach ($suffix in @('.verification.json','.sha256')) { Copy-Item -LiteralPath ($Installer+$suffix) -Destination ($copy+$suffix) }
$bytes=[IO.File]::ReadAllBytes($copy); $bytes[512]=$bytes[512] -bxor 1; [IO.File]::WriteAllBytes($copy,$bytes)
Reject {Assert-SafetyArtifact $copy $Archive} 'wrong installer hash rejected'
Copy-Item -LiteralPath $Installer -Destination $copy -Force
[IO.File]::AppendAllText(($copy+'.verification.json'),' ')
Reject {Assert-SafetyArtifact $copy $Archive} 'changed adjacent receipt rejected'
Copy-Item -LiteralPath ($Installer+'.verification.json') -Destination ($copy+'.verification.json') -Force
[IO.File]::AppendAllText(($copy+'.sha256'),' ')
Reject {Assert-SafetyArtifact $copy $Archive} 'changed checksum receipt rejected'
$badZip=Join-Path $fixture 'bad.zip'; [IO.File]::WriteAllText($badZip,'invalid')
Reject {Assert-SafetyArtifact $Installer $badZip} 'wrong package rejected'
$copyZip=Join-Path $fixture ([IO.Path]::GetFileName($Archive))
Copy-Item -LiteralPath $Archive -Destination $copyZip
Reject {Assert-SafetyArtifact $Installer $copyZip} 'missing package checksum receipt rejected'
[IO.File]::WriteAllText(($copyZip+'.sha256'),'wrong')
Reject {Assert-SafetyArtifact $Installer $copyZip} 'changed package checksum receipt rejected'

# Round trip the same receipt and identity shape saved by the preflight.
$sample=@{schema=1;artifact=$receipt;state=@{startup=@{};settings=@();target='fixture'};identity=@{console=$true;remote=$false;elevated=$false;session=1;machine='test';sid='test'}}
$sampleJson=$sample | ConvertTo-Json -Depth 16
$accepted=$true
try { Assert-SafetyBaseline ($sampleJson | ConvertFrom-Json -AsHashtable) } catch { $accepted=$false }
Check $accepted 'pinned local console preflight candidate accepted'
$current=$sampleJson | ConvertFrom-Json -AsHashtable
$current.schema=[long]2
Reject {Assert-SafetyBaseline $current} 'schema 2 without archive observation rejected'
$current.archiveVerified=$false
Reject {Assert-SafetyBaseline $current} 'schema 2 without verified ZIP rejected'
$current.archiveVerified=$true
$accepted=$true
try { Assert-SafetyBaseline $current } catch { $accepted=$false }
Check $accepted 'current private evidence schema accepted'
foreach ($change in @(
    {param($b) $b.state.Remove('startup')}, {param($b) $b.state.settings=$null},
    {param($b) $b.schema='1'}, {param($b) $b.Remove('artifact')},
    {param($b) $b.artifact.sourceCommit='other'}, {param($b) $b.artifact.installerSha256='other'},
    {param($b) $b.artifact.archiveSha256='other'}, {param($b) $b.artifact.executableSha256='other'},
    {param($b) $b.artifact.fixture=$true}, {param($b) $b.artifact.workingTreeModified='false'},
    {param($b) $b.identity.console=$false}, {param($b) $b.identity.remote=$true},
    {param($b) $b.identity.elevated=$true}, {param($b) $b.identity.session=0}
)) {
    $invalid=$sampleJson | ConvertFrom-Json -AsHashtable
    & $change $invalid
    Reject {Assert-SafetyBaseline $invalid} "invalid preflight rejected ($change)"
}
$expanded=Join-Path $fixture 'expanded'; [IO.Compression.ZipFile]::ExtractToDirectory($Archive,$expanded)
$installed=Join-Path $expanded $script:SafetyIdentity.archiveRoot
[IO.File]::WriteAllBytes((Join-Path $installed '.dac-lifecycle.lock'),[byte[]]@())
# Synthetic maintenance files establish inventory separation only, not an Inno pass.
[IO.File]::WriteAllBytes((Join-Path $installed 'unins000.exe'),[byte[]]::new(128))
[IO.File]::WriteAllText((Join-Path $installed 'unins000.dat'),'fixture')
Check (@(Assert-SafetyInstalledPayload $receipt $installed).Count -eq 3) 'all pinned product files verified separately from three maintenance files'
[IO.File]::AppendAllText((Join-Path $installed 'DAC.exe'),'tamper')
Reject {Assert-SafetyInstalledPayload $receipt $installed} 'installed executable tamper rejected'
$entry=[IO.Compression.ZipFile]::OpenRead($Archive)
try { [IO.Compression.ZipFileExtensions]::ExtractToFile($entry.GetEntry($script:SafetyIdentity.archiveRoot+'/DAC.exe'),(Join-Path $installed 'DAC.exe'),$true) } finally {$entry.Dispose()}
[IO.File]::WriteAllText((Join-Path $installed 'foreign.txt'),'preserve')
Reject {Assert-SafetyInstalledPayload $receipt $installed} 'extra file rejected without deletion'
Check ([IO.File]::ReadAllText((Join-Path $installed 'foreign.txt')) -ceq 'preserve') 'unknown installed file preserved'
# Uninstall registration, data only (no registry or installation). The first real
# installation hit a false failure because the check expected DisplayName 'DAC'.
$version=$script:SafetyIdentity.version
Check ($script:SafetyIdentity.setupName -ceq "DAC-Setup-$version-windows-x64.exe" -and
    $script:SafetyIdentity.archiveRoot -ceq "DAC-$version-windows-x64") 'pinned registration version matches the pinned Setup and package names'
$iss=[IO.File]::ReadAllText((Join-Path $PSScriptRoot '../installer/DAC.iss'))
# Current source may advance while the safety candidate stays pinned.
$manifest=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'package-manifest.json') -Raw | ConvertFrom-Json
Check ($iss -cmatch '(?m)^AppVersion=([^\r\n]+)\r?$' -and
    $manifest.archiveRoot -ceq "DAC-$($Matches[1])-windows-x64") 'current installer version matches current portable package'
Check ($iss -cmatch "(?m)^AppName=DAC\r?$" -and
    $iss -cmatch "(?m)^AppPublisher=$([regex]::Escape($script:SafetyIdentity.publisher))\r?$" -and
    $iss -cmatch '(?s)#ifdef FixtureRoot\r?\nUninstallDisplayName=[^\r\n]*\r?\n#endif' -and
    ([regex]::Matches($iss,'(?m)^UninstallDisplayName=')).Count -eq 1) 'shipping installer leaves the default AppName AppVersion uninstall name'
$target='C:\dac-fixture\Programs\DAC'
function New-Registration { [ordered]@{
    DisplayName="DAC $version"; DisplayVersion=$version; Publisher='StarlightDaemon'
    InstallLocation=$target+'\'; UninstallString='"'+$target+'\unins000.exe"' } }
function Reject-Registration([hashtable]$Change,[string]$Code,[string]$Name) {
    $registration=New-Registration
    foreach ($key in $Change.Keys) { if ($null -eq $Change[$key]) { $registration.Remove($key) } else { $registration[$key]=$Change[$key] } }
    $message=$null; try { Assert-SafetyUninstallRegistration $registration $target } catch { $message=$_.Exception.Message }
    $explained=Get-SafetyFailure ([Management.Automation.ErrorRecord]::new([Exception]::new($Code),$Code,'NotSpecified',$null))
    Check ($message -ceq $Code -and !$explained.StartsWith('Observation failed')) $Name
}
$accepted=$true; try { Assert-SafetyUninstallRegistration (New-Registration) $target } catch { $accepted=$false }
Check $accepted 'shipping uninstall registration DAC <version> accepted'
$upper=New-Registration; $upper.InstallLocation=$target.ToUpperInvariant()
$accepted=$true; try { Assert-SafetyUninstallRegistration $upper $target } catch { $accepted=$false }
Check $accepted 'install location compares case-insensitively without trailing separator'
Reject-Registration @{DisplayName='DAC'} UNINSTALL_NAME 'bare DAC uninstall name rejected'
Reject-Registration @{DisplayName='DAC isolated installer fixture'} UNINSTALL_NAME 'fixture uninstall name rejected'
Reject-Registration @{DisplayName='DAC 0.1.0-dev'} UNINSTALL_NAME 'other-version uninstall name rejected'
Reject-Registration @{DisplayName="dac $version"} UNINSTALL_NAME 'uninstall name compared case-sensitively'
Reject-Registration @{DisplayVersion='0.1.0-dev'} UNINSTALL_VERSION 'wrong uninstall version rejected'
Reject-Registration @{DisplayVersion=$null} UNINSTALL_VERSION 'missing uninstall version rejected'
Reject-Registration @{Publisher='Someone Else'} UNINSTALL_PUBLISHER 'wrong publisher rejected'
Reject-Registration @{InstallLocation='C:\dac-fixture\Programs\DAC-old\'} UNINSTALL_LOCATION 'wrong install location rejected'
Reject-Registration @{InstallLocation=$null} UNINSTALL_LOCATION 'missing install location rejected'
Reject-Registration @{UninstallString='"C:\dac-fixture\Downloads\unins000.exe"'} UNINSTALL_TARGET 'wrong uninstall command rejected'
$missing=$null; try { Assert-SafetyUninstallRegistration ([ordered]@{}) $target } catch { $missing=$_.Exception.Message }
Check ($missing -ceq 'UNINSTALL_MISSING') 'absent uninstall registration rejected'
$verifier=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'safety-verify-installed.ps1'))
Check ($verifier.Contains('Assert-SafetyUninstallRegistration $state.uninstall $state.target') -and !$verifier.Contains('DisplayName')) 'post-install verifier uses the shared registration check'
$junction=Join-Path $fixture 'junction'
$null=New-Item -ItemType Junction -Path $junction -Target $installed
Reject {Get-SafetyFileInventory $junction} 'reparse root rejected'
Reject {Resolve-SafetyPath (Join-Path $junction 'missing/child')} 'reparse ancestor with missing leaf rejected'
$canary='PRIVATE_SAFETY_CANARY'
$oldRun=[ordered]@{DAC="DAC.exe --argument $canary"}
$encoded=Get-SafetyValueDigests $oldRun
Check ($encoded.DAC -cmatch '^[A-F0-9]{64}$' -and !(ConvertTo-Json $encoded).Contains($canary)) 'registry evidence excludes raw command arguments'
$legacyRun=$oldRun | ConvertTo-Json | ConvertFrom-Json -AsHashtable
Check ((Get-SafetyValueDigests $legacyRun).DAC -ceq $encoded.DAC) 'schema 1 startup comparison survives JSON round trip'
$legacyRun.DAC+=' changed'
Check ((Get-SafetyValueDigests $legacyRun).DAC -cne $encoded.DAC) 'changed startup argument changes preservation digest'
& {
    function Get-ScheduledTask {
        $handler = [pscustomobject]@{ClassId='fixture'; Data=$canary}
        $command = [pscustomobject]@{Execute='DAC.exe'; Arguments=$canary}
        [pscustomobject]@{TaskPath='\'; TaskName='Unrelated'; State='Ready'; Actions=@($handler)}
        [pscustomobject]@{TaskPath='\'; TaskName='Controller'; State='Ready'; Actions=@($handler,$command,$command)}
    }
    $tasks = @(Get-SafetyControllerTasks)
    Check ($tasks.Count -eq 1 -and $tasks[0].TaskName -ceq 'Controller') 'multiple matching actions identify one task and unrelated tasks are skipped'
    Check (($tasks[0].PSObject.Properties.Name -join ',') -ceq 'TaskPath,TaskName,State' -and
        !(ConvertTo-Json -InputObject $tasks -Depth 8).Contains($canary)) 'scheduled-task evidence stores only task identity and state'
}
$summary=Get-SafetySummary @((New-SafetyFinding unavailable BLOCKED 'Observation unavailable.'))
$id=Save-SafetyEvidence $summary @{private=$canary;credential=$canary;windowTitle=$canary;monitorId=$canary}
$public=Get-Content -LiteralPath (Join-Path $PSScriptRoot "../out/private/safety/$id/summary.json") -Raw
Check (!$public.Contains($canary)) 'public evidence uses explicit allowlist, no private values'
$before=Get-SafetyState | ConvertTo-Json -Depth 12 -Compress
$report=(& (Join-Path $PSScriptRoot 'safety-preflight.ps1') -Installer $Installer -Archive $Archive | Out-String) | ConvertFrom-Json
$after=Get-SafetyState | ConvertTo-Json -Depth 12 -Compress
Check ($before -ceq $after) 'read-only preflight leaves product settings startup and uninstall registration unchanged'
Check (!$report.installationAuthorized -and $report.status -eq 'BLOCKED') 'preflight never authorizes installation or claims recovery'
$baseline=Join-Path $fixture 'baseline.json'
[IO.File]::WriteAllText($baseline,(@{schema=1;identity=@{sid='invalid'};state=@{}} | ConvertTo-Json -Depth 5))
$post=(& (Join-Path $PSScriptRoot 'safety-verify-installed.ps1') -Installer $Installer -Archive $Archive -Baseline $baseline | Out-String) | ConvertFrom-Json
Check (@($post.findings | Where-Object { $_.id -eq 'preservation' -and $_.status -eq 'FAIL' }).Count -eq 1) 'untrusted or incomplete baseline fails the preservation check'
Check ($before -ceq (Get-SafetyState | ConvertTo-Json -Depth 12 -Compress)) 'post-install verification does not modify state'
function Get-CimInstance { throw $canary }
function Get-ScheduledTask { throw $canary }
$deniedText=(& (Join-Path $PSScriptRoot 'safety-preflight.ps1') -Installer $Installer -Archive $Archive | Out-String)
$denied=$deniedText | ConvertFrom-Json
Check (@($denied.findings | Where-Object { $_.id -eq 'platform' -and $_.status -eq 'BLOCKED' }).Count -eq 1) 'denied platform observation blocks safely'
Check (@($denied.findings | Where-Object { $_.id -eq 'controllers' -and $_.status -eq 'BLOCKED' }).Count -eq 1) 'denied process inventory blocks safely'
Check (!$deniedText.Contains($canary)) 'exception content never reaches public summary'
Remove-Item Function:Get-CimInstance,Function:Get-ScheduledTask
$me=Get-Process -Id $PID
$foreign=(& (Join-Path $PSScriptRoot 'safety-observe.ps1') -ProcessId $PID -Executable $me.Path -StartUtc $me.StartTime.ToUniversalTime() -Seconds 1 | Out-String) | ConvertFrom-Json
Check ($foreign.status -eq 'BLOCKED' -and !$me.HasExited) 'foreign process rejected and survives'
# Parse all shipped tooling. The reviewed mutation/launch surface must remain empty.
foreach ($name in @('Safety.Common.ps1','safety-preflight.ps1','safety-verify-installed.ps1','safety-observe.ps1')) {
    $tokens=$null;$errors=$null
    $ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot $name),[ref]$tokens,[ref]$errors)
    Check ($errors.Count -eq 0) ($name+' parses')
    $text=$ast.Extent.Text
    Check ($text -notmatch '(?i)Start-Process|Stop-Process|TerminateProcess|TerminateJobObject|\.Kill\s*\(|::Start\s*\(|SetVCPFeature|SetMonitorPower|--power-helper|--stop|Set-ItemProperty|Register-ScheduledTask|CreateService|\.Save\s*\(') ($name+' has no active product, recovery or hardware operation')
}
$result=[ordered]@{verification='passed';checks=$checks.Count;passed=$checks.ToArray();productExecuted=$false;physicalDesktopQualified=$false}
[IO.File]::WriteAllText((Join-Path $fixture 'results.json'),($result | ConvertTo-Json -Depth 6))
$result | ConvertTo-Json -Depth 6
exit 0
