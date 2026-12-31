# Puts Trace on this Windows with its installer, looks at every page of it, works the installed program, installs again over it, and removes it.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System; using System.Runtime.InteropServices; using System.Text;
public class W { [DllImport("user32.dll")] public static extern IntPtr FindWindow(string c, string t); [DllImport("user32.dll")] public static extern IntPtr GetDlgItem(IntPtr h, int i); [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, IntPtr l); [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l); [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
 [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n); [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h); [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h); [DllImport("user32.dll")] public static extern bool IsWindowEnabled(IntPtr h); [StructLayout(LayoutKind.Sequential)] public struct R { public int l, t, r, b; } [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r); [DllImport("user32.dll")] public static extern bool SetProcessDPIAware(); }
'@
[W]::SetProcessDPIAware() | Out-Null
$log = "$env:OUT/logs/installer.log"; function say($t) { Write-Host $t; Add-Content $log $t }
function look($name, $h) { $r = New-Object W+R; if ($h) { [W]::SetForegroundWindow($h) | Out-Null; Start-Sleep -Milliseconds 500; [W]::GetWindowRect($h, [ref]$r) | Out-Null } else { $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds; $r.r = $b.Width; $r.b = $b.Height }
  $p = New-Object System.Drawing.Bitmap(($r.r - $r.l), ($r.b - $r.t)); $g = [System.Drawing.Graphics]::FromImage($p); $g.CopyFromScreen($r.l, $r.t, 0, 0, $p.Size); $p.Save("$env:OUT/shots/$name.png"); $g.Dispose(); $p.Dispose() }
function caption($h, $id) { $s = New-Object System.Text.StringBuilder 300; [W]::GetWindowText([W]::GetDlgItem($h, $id), $s, 300) | Out-Null; $s.ToString() }
function press($h) { [W]::PostMessage($h, 0x111, [IntPtr]1, [W]::GetDlgItem($h, 1)) | Out-Null }
function must($ok, $why) { if (-not $ok) { say "FAIL  $why"; look 'installer-failed' $null; throw $why } else { say "ok    $why" } }
function window($t, $s = 30) { for ($i = 0; $i -lt $s * 5; $i++) { foreach ($n in $t, "$t ") { $h = [W]::FindWindow('#32770', $n); if ($h -ne [IntPtr]::Zero -and [W]::IsWindowVisible($h)) { return $h } }; Start-Sleep -Milliseconds 200 }; return [IntPtr]::Zero }   # while it works its name ends with a blank

$setup = (Get-ChildItem dist/Trace-Setup-*.exe).FullName; $home_ = "$env:LOCALAPPDATA\Programs\SlidePace"; $exe = "$home_\SlidePace.exe"; $data = "$env:APPDATA\SlidePace"
$gone = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\SlidePace'
say "$setup $([math]::Round((Get-Item $setup).Length / 1MB, 1)) MB"

# 1: with its pages, like he does it
Start-Process $setup
$h = window 'Trace'; must ($h -ne [IntPtr]::Zero) 'the installer opens'
Start-Sleep 2; look 'installer-1' $h; must ((caption $h 1) -match 'Install') "its button says Install ($(caption $h 1))"
press $h; Start-Sleep 3; look 'installer-2' $h
for ($i = 0; $i -lt 300; $i++) { if ((caption $h 1) -match 'Finish') { break }; Start-Sleep -Milliseconds 500 }
Start-Sleep 1; look 'installer-3' $h; must ((caption $h 1) -match 'Finish') 'it comes to its end'
must (Test-Path $exe) 'the program is there'; must (Test-Path "$([Environment]::GetFolderPath('Desktop'))\Trace.lnk") 'it is on the desktop'; must (Test-Path "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Trace.lnk") 'it is in the Start menu'; must ((Get-ItemProperty $gone).DisplayVersion) 'Windows lists it among the apps'
press $h; Start-Sleep 12; must (@(Get-Process SlidePace -ErrorAction SilentlyContinue).Count -gt 0) 'it opens by itself at the end'; look 'installed-first' $null
must (Test-Path "$data") 'it has a place for the records'
# left alone, it must cost the laptop nothing
function cpu { (Get-Process SlidePace -ErrorAction SilentlyContinue | Measure-Object -Property CPU -Sum).Sum }
Start-Sleep 25; $c = cpu; Start-Sleep 20; $busy = ((cpu) - $c) / 20 * 100; $mem = (Get-Process SlidePace | Measure-Object -Property WorkingSet64 -Sum).Sum / 1MB; say ("at rest: {0:N1} % of one core, {1:N0} MB" -f $busy, $mem); must ($busy -lt 12) 'at rest it leaves the laptop alone'

# 2: a new version over the running program, opened like he opens it: it asks nothing and opens Trace again; what he studied stays
# the picture on the desktop is the one of a version that still had the old name
Move-Item "$([Environment]::GetFolderPath('Desktop'))\Trace.lnk" "$([Environment]::GetFolderPath('Desktop'))\SlidePace.lnk"
$mark = "$data\ledger.jsonl"; if (-not (Test-Path $mark)) { Set-Content $mark '' }; $before = (Get-FileHash $mark).Hash; $was = @(Get-Process SlidePace).Id
$p = Start-Process $setup -PassThru; $h = window 'Trace'; must ($h -ne [IntPtr]::Zero) 'the new version opens'; Start-Sleep 2; if ([W]::IsWindow($h)) { look 'installer-again' $h }
for ($i = 0; $i -lt 480 -and -not $p.HasExited; $i++) { Start-Sleep -Milliseconds 500 }; must ($p.HasExited) "it asks nothing ($([math]::Round($i / 2 + 2)) s)"; must ($p.ExitCode -eq 0) 'and comes to a good end'
for ($i = 0; $i -lt 60 -and @(Get-Process SlidePace -ErrorAction SilentlyContinue).Count -eq 0; $i++) { Start-Sleep -Milliseconds 500 }; Start-Sleep 6; $is = @(Get-Process SlidePace -ErrorAction SilentlyContinue).Id; must ($is.Count -gt 0) 'the new version opens by itself'; must (@($is | Where-Object { $was -contains $_ }).Count -eq 0) 'and it is the new one'; must ((Get-FileHash $mark).Hash -eq $before) 'the records did not change'; look 'installed-again' $null
must ((Test-Path "$([Environment]::GetFolderPath('Desktop'))\Trace.lnk") -and -not (Test-Path "$([Environment]::GetFolderPath('Desktop'))\SlidePace.lnk")) 'the old name is gone from the desktop, the new one is there'

# and once more without any window
$p = Start-Process $setup '/S' -PassThru; must ($p.WaitForExit(240000)) 'a second time over the running program'; must ($p.ExitCode -eq 0) 'without trouble'
must (@(Get-Process SlidePace -ErrorAction SilentlyContinue).Count -eq 0) 'the running program closed by itself'; must ((Get-FileHash $mark).Hash -eq $before) 'the records did not change'
Remove-Item "$([Environment]::GetFolderPath('Desktop'))\Trace.lnk"; $p = Start-Process $setup '/S' -PassThru; $p.WaitForExit(240000) | Out-Null; must (-not (Test-Path "$([Environment]::GetFolderPath('Desktop'))\Trace.lnk")) 'the picture he took off the desktop does not come back'

# 3: the installed program goes through the same tests
Remove-Item "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Electron.lnk" -ErrorAction SilentlyContinue; Get-ChildItem "$env:APPDATA\Microsoft\Windows\Start Menu\Programs" -Filter *.lnk | ForEach-Object { say "       start menu: $($_.Name)" }; Remove-Item 'HKCU:\Software\Classes\AppUserModelId\io.github.slidepace.windows' -Recurse -ErrorAction SilentlyContinue
$env:SP_EXE = $exe; node test/all.mjs quick Pomodoro reading library 'real desktop' 2>&1 | Tee-Object -FilePath "$env:OUT/logs/installed.log"; must ($LASTEXITCODE -eq 0) 'the installed program works'
node test/icon.mjs 2>&1 | Tee-Object -FilePath "$env:OUT/logs/icon.log"; must ($LASTEXITCODE -eq 0) 'it wears the picture he chooses, on its shortcuts too'

# 4: away again
$p = Start-Process "$home_\Uninstall SlidePace.exe" '/S' -PassThru; $p.WaitForExit(120000) | Out-Null; for ($i = 0; $i -lt 60 -and (Test-Path $exe); $i++) { Start-Sleep 1 }
must (-not (Test-Path $exe)) 'the program is gone'; must (Test-Path $mark) 'what he studied is still there'; must (-not (Test-Path $gone)) 'Windows does not list it any more'; must (-not (Test-Path "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Trace.lnk")) 'the Start menu is clean'
say 'all of the installer works'
