#Requires -Version 7.0
# Stage verified release files for a draft GitHub prerelease. Runs only after every
# CI phase has passed. It copies already-verified outputs; it never builds, signs,
# executes the product, uploads, tags or publishes anything.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Tag,
    [string]$PackageDirectory = 'build/ci-package',
    [string]$InstallerDirectory = 'build/ci-installer',
    [string]$OutputDirectory = 'build/release',
    [string]$Changelog = 'CHANGELOG.md'
)
. (Join-Path $PSScriptRoot 'Package.Common.ps1')
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$spec = Get-PackageSpecification
if ($spec.archiveRoot -cnotmatch '^DAC-(?<version>[0-9]+\.[0-9]+\.[0-9]+(?:-[a-z]+\.[0-9]+)?)-windows-x64$') {
    throw 'Package manifest does not declare a release version.'
}
$version = $Matches.version
# The tag is the only release trigger, so it must name exactly the built version.
if ($Tag -cne ('v' + $version)) { throw 'Release tag does not match the product version.' }
$prerelease = $version.Contains('-')

$utf8 = [Text.UTF8Encoding]::new($false)
function Get-VerifiedFile([string]$Directory, [string]$Name) {
    $path = Resolve-PackageLocalPath $root (Join-Path $Directory $Name)
    $receiptPath = $path + '.sha256'
    foreach ($file in @($path, $receiptPath)) {
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing verified release input: $Name" }
    }
    $digest = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
    if ([IO.File]::ReadAllText($receiptPath) -cne ($digest + '  ' + $Name + "`n")) {
        throw "Release input does not match its checksum receipt: $Name"
    }
    [pscustomobject]@{ name = $Name; path = $path; receipt = $receiptPath; sha256 = $digest; bytes = (Get-Item -LiteralPath $path).Length }
}
$inputs = @(
    Get-VerifiedFile $InstallerDirectory ('DAC-Setup-' + $version + '-windows-x64.exe')
    Get-VerifiedFile $PackageDirectory ($spec.archiveRoot + '.zip')
)

# Release notes come from the matching CHANGELOG section, so a release cannot ship
# without a written entry.
$changelogPath = Resolve-PackageLocalPath $root $Changelog
$lines = [IO.File]::ReadAllText($changelogPath).Replace("`r`n", "`n").Split("`n")
$start = -1
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -cmatch ('^## ' + [regex]::Escape($version) + '(?:\s|$)')) { $start = $i; break }
}
if ($start -lt 0) { throw 'CHANGELOG.md has no section for this version.' }
$end = $lines.Count
for ($i = $start + 1; $i -lt $lines.Count; $i++) { if ($lines[$i].StartsWith('## ')) { $end = $i; break } }
$section = ($lines[($start + 1)..($end - 1)] -join "`n").Trim()
if (-not $section) { throw 'CHANGELOG.md section for this version is empty.' }

$output = Resolve-PackageLocalPath $root $OutputDirectory
if (Test-Path -LiteralPath $output) { throw 'Refusing to overwrite an existing release stage.' }
$assets = Join-Path $output 'assets'
New-Item -ItemType Directory -Path $assets -Force | Out-Null
foreach ($file in $inputs) {
    Copy-Item -LiteralPath $file.path -Destination (Join-Path $assets $file.name)
    Copy-Item -LiteralPath $file.receipt -Destination (Join-Path $assets ($file.name + '.sha256'))
}
[string[]]$names = @($inputs.name)
[Array]::Sort($names, [StringComparer]::Ordinal)
$sums = foreach ($name in $names) { ($inputs | Where-Object name -ceq $name).sha256 + '  ' + $name }
[IO.File]::WriteAllText((Join-Path $assets 'SHA256SUMS.txt'), ($sums -join "`n") + "`n", $utf8)

$setup = $inputs[0]; $zip = $inputs[1]
$notes = @(
    $section
    ''
    '## Downloads'
    ''
    ('- **Installer:** `' + $setup.name + '`. Installs for the current user only, without administrator rights, in `%LOCALAPPDATA%\Programs\DAC`. It does not start DAC, register login startup or change existing settings.')
    ('- **Portable:** `' + $zip.name + '`. Extract to a folder you control and run `DAC.exe`.')
    '- **Checksums:** `SHA256SUMS.txt` and one `.sha256` file per download.'
    ''
    'Automatic protection and hardware power control are off until you turn them on. Emergency exit: Ctrl+Alt+Shift+F12, or `DAC.exe --stop`.'
    ''
    '## Unsigned build'
    ''
    'These files are not code-signed. Windows SmartScreen may warn that the publisher is unknown; choose **More info**, then **Run anyway**, only after checking the checksum. In PowerShell:'
    ''
    '```powershell'
    ('(Get-FileHash .\' + $setup.name + ' -Algorithm SHA256).Hash.ToLower()')
    '```'
    ''
    ('Expected: `' + $setup.sha256 + '`')
    ''
    ('Portable ZIP: `' + $zip.sha256 + '`')
    ''
    '## Status'
    ''
    'This is a prerelease for Windows 11 x64. Automated tests run on private desktops with simulated hardware; DAC has not been qualified on real monitors, and hardware power control (DDC/CI) is experimental. See docs/QUALIFICATION.md in the repository for what remains.'
)
if (-not $prerelease) { $notes = $notes[0..($notes.Count - 5)] }
[IO.File]::WriteAllText((Join-Path $output 'release-notes.md'), ($notes -join "`n") + "`n", $utf8)
[ordered]@{ tag = $Tag; version = $version; prerelease = $prerelease; assets = @(Get-ChildItem -LiteralPath $assets -File | Sort-Object Name | ForEach-Object Name) } |
    ConvertTo-Json -Compress
