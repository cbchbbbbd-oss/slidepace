// Lays one window of Trace on the desktop: behind every other window, and still there after Win+D.
// Windows keeps a window that belongs to the desktop's own window (Progman) in its place when all others are put away.
// TraceDesk <window>          lays it there
// TraceDesk <window> look     only says whether it lies there (0: yes)
using System;
using System.Runtime.InteropServices;

static class TraceDesk
{
    const int Owner = -8;
    static readonly IntPtr Bottom = new IntPtr(1);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowW(string kind, string name);
    [DllImport("user32.dll", SetLastError = true)] static extern IntPtr SetWindowLongPtrW(IntPtr window, int what, IntPtr value);
    [DllImport("user32.dll")] static extern IntPtr GetWindowLongPtrW(IntPtr window, int what);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr window, IntPtr after, int x, int y, int w, int h, uint how);
    [DllImport("user32.dll")] static extern bool IsWindow(IntPtr window);

    static int Main(string[] said)
    {
        long n;
        if (said.Length < 1 || !long.TryParse(said[0], out n)) return 2;
        IntPtr window = new IntPtr(n), desktop = FindWindowW("Progman", null);
        if (!IsWindow(window) || desktop == IntPtr.Zero) return 3;
        if (said.Length > 1) return GetWindowLongPtrW(window, Owner) == desktop ? 0 : 1;
        SetWindowLongPtrW(window, Owner, desktop);
        // no size, no place, no focus: only behind everything
        SetWindowPos(window, Bottom, 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0010);
        return GetWindowLongPtrW(window, Owner) == desktop ? 0 : 1;
    }
}
