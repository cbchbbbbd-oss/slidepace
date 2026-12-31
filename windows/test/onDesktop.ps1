# Only on GitHub's Windows, where nobody is working: all windows are put away as with Win+D. What lies at this place of the screen then? Says the number of the program.
param([int]$x, [int]$y)
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class Look {
  public struct P { public int X, Y; }
  [DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(P p);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr w, out uint id);
}
'@
function Read-Place { $p = New-Object Look+P; $p.X = $x; $p.Y = $y; $id = [uint32]0; [void][Look]::GetWindowThreadProcessId([Look]::WindowFromPoint($p), [ref]$id); $id }
$shell = New-Object -ComObject Shell.Application
$shell.ToggleDesktop(); Start-Sleep -Milliseconds 1500
$seen = Read-Place
$shell.ToggleDesktop(); Start-Sleep -Milliseconds 800
Write-Output $seen
