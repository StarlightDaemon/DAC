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
    $receiptPath = Resolve-PackageLocalPath $root ($path + '.sha256')
    foreach ($file in @($path, $receiptPath)) {
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing verified release input: $Name" }
    }
    $digest = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
    if ([IO.File]::ReadAllText($receiptPath) -cne ($digest + '  ' + $Name + "`n")) {
        throw "Release input does not match its checksum receipt: $Name"
    }
    [pscustomobject]@{ name = $Name; path = $path; sha256 = $digest }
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
    if ($lines[$i] -cnotmatch ('^## ' + [regex]::Escape($version) + '(?:\s|$)')) { continue }
    if ($start -ge 0) { throw 'CHANGELOG.md has duplicate sections for this version.' }
    $date = [datetime]::MinValue
    if ($lines[$i] -cnotmatch ('^## ' + [regex]::Escape($version) + ' — ([0-9]{4}-[0-9]{2}-[0-9]{2})$') -or
        -not [datetime]::TryParseExact($Matches[1], 'yyyy-MM-dd', [cultureinfo]::InvariantCulture,
            [Globalization.DateTimeStyles]::None, [ref]$date)) { throw 'CHANGELOG.md needs a dated release heading.' }
    $start = $i
}
if ($start -lt 0) { throw 'CHANGELOG.md has no section for this version.' }
$end = $lines.Count
for ($i = $start + 1; $i -lt $lines.Count; $i++) { if ($lines[$i].StartsWith('## ')) { $end = $i; break } }
$section = [string]::Join("`n", $lines, $start + 1, $end - $start - 1).Trim()
if (-not $section) { throw 'CHANGELOG.md section for this version is empty.' }

$output = Resolve-PackageLocalPath $root $OutputDirectory
if (Test-Path -LiteralPath $output) { throw 'Refusing to overwrite an existing release stage.' }
[string[]]$names = @($inputs.name)
[Array]::Sort($names, [StringComparer]::Ordinal)
$sums = foreach ($name in $names) { ($inputs | Where-Object name -ceq $name).sha256 + '  ' + $name }

$setup = $inputs[0]; $zip = $inputs[1]
$notes = @(
    $section
    ''
    '## Downloads'
    ''
    ('- **Installer:** Open `' + $setup.name + '` and choose **Install**. On a fresh install, leave **Open DAC and choose display settings** selected and click **Finish**. You can reopen DAC from Start. For sign-in startup, right-click its tray icon and choose **Settings & setup → Start DAC when I sign in**.')
    ('- **Portable:** `' + $zip.name + '`. Extract to a folder you control and run `DAC.exe`.')
    '- **Checksums:** `SHA256SUMS.txt` and one `.sha256` file per download.'
    ''
    'Automatic protection and hardware power control are off until you turn them on. Emergency exit: Ctrl+Alt+Shift+F12, or `DAC.exe --stop`.'
    ''
    '## Unsigned build'
    ''
    'These files are not code-signed. Windows may display an unknown publisher. If your PC requires signed software, wait for a signed build. To verify the download checksum in PowerShell:'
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
# Keep incomplete output out of the release directory, including when two jobs race.
$pending = Resolve-PackageLocalPath $root ($output + '.' + [Guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $pending
try {
    $assets = Join-Path $pending 'assets'
    $null = New-Item -ItemType Directory -Path $assets
    foreach ($file in $inputs) {
        $staged = Join-Path $assets $file.name
        [IO.File]::Copy($file.path, $staged)
        if ((Get-FileHash -LiteralPath $staged).Hash -ne $file.sha256) { throw 'Release input changed during staging.' }
        [IO.File]::WriteAllText($staged + '.sha256', $file.sha256 + '  ' + $file.name + "`n", $utf8)
    }
    [IO.File]::WriteAllText((Join-Path $assets 'SHA256SUMS.txt'), ($sums -join "`n") + "`n", $utf8)
    [IO.File]::WriteAllText((Join-Path $pending 'release-notes.md'), ($notes -join "`n") + "`n", $utf8)
    $assetNames = @(Get-ChildItem -LiteralPath $assets -File | Sort-Object Name | ForEach-Object Name)
    [IO.Directory]::Move($pending, $output)
} finally {
    if ([IO.Directory]::Exists($pending)) { [IO.Directory]::Delete($pending, $true) }
}
[ordered]@{ tag = $Tag; version = $version; prerelease = $prerelease; assets = $assetNames } |
    ConvertTo-Json -Compress
