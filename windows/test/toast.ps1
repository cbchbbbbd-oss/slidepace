# Takes a picture of the whole desktop with the message that has dropped down, and presses one of its buttons with the mouse.
# The shell keeps its messages out of reach of every automation, so the button is found by its place: messages stand at the lower right edge.
param([string]$Picture, [int]$Button = 0, [switch]$Clear)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System; using System.Runtime.InteropServices;
public class M { [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y); [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, IntPtr e); [DllImport("user32.dll")] public static extern bool SetProcessDPIAware(); }
'@
[M]::SetProcessDPIAware() | Out-Null
if ($Clear) { [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null; try { [Windows.UI.Notifications.ToastNotificationManager]::History.Clear('io.github.slidepace.windows') } catch { "clear: $_" }; Start-Sleep 1; exit 0 }
function look { $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds; $p = New-Object System.Drawing.Bitmap($b.Width, $b.Height); $g = [System.Drawing.Graphics]::FromImage($p); $g.CopyFromScreen(0, 0, 0, 0, $p.Size); $g.Dispose(); return $p }
$area = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea; $x = $area.Right - 17; $y = $area.Bottom - 14
# it has dropped down when its card stands there: the same light colour at its lower edge, from left to right
function there($p) { $c = $p.GetPixel($x - 355, $y - 100); foreach ($d in 340, 250, 125, 12) { $q = $p.GetPixel($x - $d, $y - 6); if ([Math]::Abs($q.R - $c.R) + [Math]::Abs($q.G - $c.G) + [Math]::Abs($q.B - $c.B) -gt 24) { return $false } }; return $true }
$p = $null; $ok = $false; for ($i = 0; $i -lt 60 -and -not $ok; $i++) { if ($p) { $p.Dispose() }; $p = look; $ok = there $p; if (-not $ok) { Start-Sleep -Milliseconds 300 } }
if ($ok) { Start-Sleep -Milliseconds 900; $p.Dispose(); $p = look }
$p.Save($Picture); if (-not $ok) { 'nothing dropped down'; exit 3 }
if ($Button) { $cx = $x - @(309, 224, 139, 54)[$Button - 1]; $cy = $y - 40; [M]::SetCursorPos($cx, $cy) | Out-Null; Start-Sleep -Milliseconds 250; [M]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 60; [M]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero); "pressed the button at $cx, $cy" }
