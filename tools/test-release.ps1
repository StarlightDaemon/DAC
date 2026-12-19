#Requires -Version 7.0
# Regression fixtures for stage-release.ps1. Uses synthetic files only: no build,
# product execution, network, tag or release.
[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Package.Common.ps1')
$repository = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$spec = Get-PackageSpecification
$version = $spec.archiveRoot -creplace '^DAC-(.+)-windows-x64$', '$1'
$tag = 'v' + $version
$private = Join-Path $repository ('out/private/release-regression/' + [Guid]::NewGuid().ToString('N'))
$pwsh = (Get-Process -Id $PID).Path
$utf8 = [Text.UTF8Encoding]::new($false)
$script:checks = 0

function New-Fixture([string]$Name, [switch]$TamperReceipt, [switch]$OmitArchive, [string]$ChangelogText) {
    $base = Join-Path $private $Name
    $package = Join-Path $base 'package'; $installer = Join-Path $base 'installer'
    New-Item -ItemType Directory -Path $package, $installer -Force | Out-Null
    $files = @(
        @{ directory = $installer; name = 'DAC-Setup-' + $version + '-windows-x64.exe' }
        @{ directory = $package; name = $spec.archiveRoot + '.zip' }
    )
    foreach ($file in $files) {
        if ($OmitArchive -and $file.name.EndsWith('.zip')) { continue }
        $path = Join-Path $file.directory $file.name
        [IO.File]::WriteAllBytes($path, [Text.Encoding]::ASCII.GetBytes('synthetic ' + $file.name))
        $digest = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($TamperReceipt -and $file.name.EndsWith('.exe')) { $digest = '0' * 64 }
        [IO.File]::WriteAllText($path + '.sha256', $digest + '  ' + $file.name + "`n", $utf8)
    }
    if (-not $PSBoundParameters.ContainsKey('ChangelogText')) {
        $ChangelogText = "# Changelog`n`n## $version — 2024-02-29`n`n- Fixture entry.`n`n## 0.0.1 — older`n`n- Older entry.`n"
    }
    $changelog = Join-Path $base 'CHANGELOG.md'
    [IO.File]::WriteAllText($changelog, $ChangelogText, $utf8)
    [pscustomobject]@{ base = $base; package = $package; installer = $installer; changelog = $changelog; output = Join-Path $base 'release' }
}
function Invoke-Stage($Fixture, [string]$Tag) {
    $arguments = @('-NoProfile', '-File', (Join-Path $PSScriptRoot 'stage-release.ps1'), '-Tag', $Tag,
        '-PackageDirectory', $Fixture.package, '-InstallerDirectory', $Fixture.installer,
        '-OutputDirectory', $Fixture.output, '-Changelog', $Fixture.changelog)
    $null = & $pwsh @arguments 2>&1
    return $LASTEXITCODE
}
function Assert-Release([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw ('Release staging regression: ' + $Message) }
    $script:checks++
}

try {
    foreach ($preview in @($true,$false)) {
        $status=Get-ReleaseStatus $preview
        Assert-Release ($status.Contains('prerelease') -eq $preview) 'prerelease label does not follow the version'
        Assert-Release ($status.Contains('not been qualified on real monitors') -and $status.Contains('DDC/CI) is experimental')) 'qualification warning must survive a stable version'
    }
    $good = New-Fixture 'good'
    Assert-Release ((Invoke-Stage $good $tag) -eq 0) 'valid inputs were rejected'
    $assets = Join-Path $good.output 'assets'
    $setupName = 'DAC-Setup-' + $version + '-windows-x64.exe'; $zipName = $spec.archiveRoot + '.zip'
    $expected = @($setupName, ($setupName + '.sha256'), $zipName, ($zipName + '.sha256'), 'SHA256SUMS.txt') | Sort-Object
    $actual = @(Get-ChildItem -LiteralPath $assets -File | ForEach-Object Name) | Sort-Object
    Assert-Release (($actual -join '|') -ceq ($expected -join '|')) 'unexpected asset set'
    $sums = [IO.File]::ReadAllText((Join-Path $assets 'SHA256SUMS.txt'))
    foreach ($name in @($setupName, $zipName)) {
        $digest = (Get-FileHash -LiteralPath (Join-Path $assets $name) -Algorithm SHA256).Hash.ToLowerInvariant()
        Assert-Release ($sums.Contains($digest + '  ' + $name + "`n")) ('SHA256SUMS.txt is missing ' + $name)
        Assert-Release ([IO.File]::ReadAllText((Join-Path $assets ($name + '.sha256'))) -ceq ($digest + '  ' + $name + "`n")) ('Wrong staged receipt for ' + $name)
    }
    $notes = [IO.File]::ReadAllText((Join-Path $good.output 'release-notes.md'))
    Assert-Release ($notes.StartsWith("- Fixture entry.`n") -and -not $notes.Contains('Older entry')) 'notes do not hold exactly the version section'
    Assert-Release ($notes.Contains('not code-signed') -and $notes.Contains('not been qualified on real monitors')) 'notes are missing the unsigned or qualification notice'

    Assert-Release ((Invoke-Stage $good $tag) -ne 0) 'an existing release stage was overwritten'
    Assert-Release ((Invoke-Stage (New-Fixture 'wrong-tag') 'v0.0.0') -ne 0) 'a mismatched tag was accepted'
    Assert-Release ((Invoke-Stage (New-Fixture 'bare-tag') $version) -ne 0) 'a tag without the v prefix was accepted'
    Assert-Release ((Invoke-Stage (New-Fixture 'tampered' -TamperReceipt) $tag) -ne 0) 'a tampered checksum receipt was accepted'
    Assert-Release ((Invoke-Stage (New-Fixture 'missing' -OmitArchive) $tag) -ne 0) 'a missing archive was accepted'
    Assert-Release ((Invoke-Stage (New-Fixture 'no-section' -ChangelogText "# Changelog`n`n## 0.0.1`n`n- Older.`n") $tag) -ne 0) 'a missing CHANGELOG section was accepted'
    $heading = "## $version — 2024-02-29"
    $invalidSections = [ordered]@{
        'unreleased' = "## $version — unreleased`n- Entry."
        'impossible-date' = "## $version — 2025-02-29`n- Entry."
        'adjacent-heading' = "$heading`n## 0.0.1`n- Older."
        'empty-at-eof' = $heading
        'blank-section' = "$heading`n  `n## 0.0.1`n- Older."
        'duplicate-version' = "$heading`n- One.`n$heading`n- Two."
    }
    foreach ($case in $invalidSections.GetEnumerator()) {
        $bad = New-Fixture $case.Key -ChangelogText $case.Value
        Assert-Release ((Invoke-Stage $bad $tag) -ne 0) ('invalid section accepted: ' + $case.Key)
        Assert-Release (-not (Test-Path -LiteralPath $bad.output)) ('invalid stage left behind: ' + $case.Key)
    }
    Assert-Release ((Invoke-Stage (New-Fixture 'final-section' -ChangelogText "$heading`n- Entry.") $tag) -eq 0) 'a final section without a trailing newline was rejected'
} finally {
    if (Test-Path -LiteralPath $private) { Remove-Item -LiteralPath $private -Recurse -Force }
}
Write-Output ('Release staging checks passed: ' + $script:checks + '.')
