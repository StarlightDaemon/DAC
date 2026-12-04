#Requires -Version 7.0
# Both fixture workers must verify the runner's desktop before launching DAC.
if (-not ('DacPrivateTestDesktop' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;

public static class DacPrivateTestDesktop {
    [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
    [DllImport("kernel32.dll")] static extern IntPtr GetCurrentProcess();
    [DllImport("kernel32.dll")] static extern bool IsProcessInJob(IntPtr process, IntPtr job, out bool member);
    [DllImport("user32.dll")] static extern IntPtr GetThreadDesktop(uint thread);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)]
    static extern bool GetUserObjectInformation(IntPtr handle, int index, StringBuilder value, int size, out int needed);

    public static bool Isolated() {
        var name = new StringBuilder(512);
        bool member;
        int needed;
        return IsProcessInJob(GetCurrentProcess(), IntPtr.Zero, out member) && member &&
            GetUserObjectInformation(GetThreadDesktop(GetCurrentThreadId()), 2, name, name.Capacity * 2, out needed) &&
            name.ToString().StartsWith("DAC-Isolated-Test-", StringComparison.Ordinal);
    }
}
'@
}
if (-not [DacPrivateTestDesktop]::Isolated()) {
    throw 'Requires the existing contained private-desktop runner.'
}
