#Requires -Version 7.0
# Called by test-installer.ps1 on a fresh private desktop, using its fixture Setup.
[CmdletBinding()]
param([Parameter(Mandatory)][ValidatePattern('^[0-9a-f]{32}$')][string]$FixtureId)
$ErrorActionPreference='Stop'
& (Join-Path $PSScriptRoot 'Assert-PrivateTestDesktop.ps1')
$fixture=Join-Path $PSScriptRoot "../out/private/installer/$FixtureId"
$setup=(Get-Item -LiteralPath (Join-Path $fixture 'compiler/DAC-Setup-0.1.0-alpha.1-windows-x64-fixture.exe')).FullName
$product=[IO.Path]::GetFullPath((Join-Path $fixture 'installed/DAC.exe'))
if (Test-Path -LiteralPath $product) {throw 'Wizard fixture requires a fresh install.'}
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class DacFixtureWizard {
    [DllImport("user32.dll", CharSet=CharSet.Unicode)]
    public static extern IntPtr FindWindow(string cls,string caption);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)]
    static extern IntPtr FindWindowEx(IntPtr parent,IntPtr previous,string cls,string caption);
    [DllImport("user32.dll")] static extern bool IsWindowEnabled(IntPtr window);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr window);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)]
    static extern IntPtr SendMessageTimeout(IntPtr window,uint message,IntPtr size,StringBuilder value,uint flags,uint timeout,out IntPtr result);
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr window,uint message,IntPtr w,IntPtr l);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr window,out uint pid);

    public static string Advance() {
        var form=FindWindow("TWizardForm",null);
        if (form==IntPtr.Zero) return "";
        var button=IntPtr.Zero;
        while ((button=FindWindowEx(form,button,"TNewButton",null))!=IntPtr.Zero) {
            if (!IsWindowVisible(button) || !IsWindowEnabled(button)) continue;
            var caption=new StringBuilder(80);
            IntPtr length;
            if (SendMessageTimeout(button,0x000d,(IntPtr)caption.Capacity,caption,2,500,out length)==IntPtr.Zero) continue;
            var text=caption.ToString().Replace("&","");
            if (text!="Next" && text!="Install" && text!="Finish") continue;
            if (PostMessage(button,0x00f5,IntPtr.Zero,IntPtr.Zero)) return text;
        }
        return "";
    }
}
'@
function Complete-Wizard([string]$Log) {
    $start=[Diagnostics.ProcessStartInfo]::new($setup)
    $start.UseShellExecute=$false
    $start.ArgumentList.Add('/NORESTART')
    $start.ArgumentList.Add('/LOG='+$Log)
    $wizard=[Diagnostics.Process]::Start($start)
    $clicked=[Collections.Generic.List[string]]::new()
    $timer=[Diagnostics.Stopwatch]::StartNew()
    while (-not $wizard.HasExited -and $timer.Elapsed.TotalSeconds -lt 25) {
        $button=[DacFixtureWizard]::Advance()
        if ($button) {$clicked.Add($button)}
        Start-Sleep -Milliseconds 200
    }
    if (-not $wizard.HasExited -or $wizard.ExitCode -ne 0 -or
        -not $clicked.Contains('Install') -or -not $clicked.Contains('Finish')) {
        throw ('Fixture could not complete the installation wizard. Buttons: '+($clicked -join ', '))
    }
}
$freshLog=Join-Path $fixture 'wizard.log'
Complete-Wizard $freshLog
$timer=[Diagnostics.Stopwatch]::StartNew()
do {
    $window=[DacFixtureWizard]::FindWindow('DAC-Setup','Quick setup — DAC — Display Activity Controls')
    if ($window -ne [IntPtr]::Zero) {break}
    Start-Sleep -Milliseconds 50
} while ($timer.Elapsed.TotalSeconds -lt 5)
if ($window -eq [IntPtr]::Zero) {throw 'Finish did not open Quick setup.'}
[uint32]$owner=0
$null=[DacFixtureWizard]::GetWindowThreadProcessId($window,[ref]$owner)
$app=[Diagnostics.Process]::GetProcessById($owner)
# Retain a handle while the process is alive so its exit code stays available.
[void]$app.Handle
if ($app.MainModule.FileName -ine $product) {throw 'Quick setup belongs to an unexpected executable.'}
if (-not $app.WaitForExit(12000)) {throw 'The bounded Quick setup process did not exit.'}
if ($app.ExitCode -ne 0) {throw ('Quick setup exited with code '+$app.ExitCode)}
$app.Dispose()
Write-Output 'Interactive Install and Finish opened Quick setup from the installed executable on the private desktop.'
$upgradeLog=Join-Path $fixture 'wizard-upgrade.log'
Complete-Wizard $upgradeLog
$launchLine='^\S+ \S+\s+Filename: '+[regex]::Escape($product)+'$'
if (-not (Select-String -LiteralPath $freshLog -Pattern $launchLine) -or
    (Select-String -LiteralPath $upgradeLog -Pattern $launchLine)) {
    throw 'Expected the installed executable to launch on first install only.'
}
Write-Output 'An interactive upgrade finished without relaunching DAC.'
