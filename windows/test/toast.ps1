# Looks for the message that drops down on the desktop of Windows, takes a picture of the whole screen, and presses one of its buttons.
param([string]$Picture, [string]$Press)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, UIAutomationClient, UIAutomationTypes
$A = [System.Windows.Automation.AutomationElement]; $T = [System.Windows.Automation.TreeScope]; $any = [System.Windows.Automation.Condition]::TrueCondition
function toast { foreach ($w in $A::RootElement.FindAll($T::Children, $any)) { if ($w.Current.ClassName -eq 'Windows.UI.Core.CoreWindow' -and $w.Current.Name -match 'notification') { return $w } } return $null }
$w = $null; for ($i = 0; $i -lt 80 -and -not $w; $i++) { $w = toast; if (-not $w) { Start-Sleep -Milliseconds 250 } }
Start-Sleep -Milliseconds 900
$b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds; $p = New-Object System.Drawing.Bitmap($b.Width, $b.Height); $g = [System.Drawing.Graphics]::FromImage($p); $g.CopyFromScreen(0, 0, 0, 0, $p.Size); $p.Save($Picture)
if (-not $w) { 'nothing dropped down'; foreach ($x in $A::RootElement.FindAll($T::Children, $any)) { "  $($x.Current.ClassName) | $($x.Current.Name)" }; exit 3 }
$all = @($w.FindAll($T::Descendants, $any)); foreach ($e in $all) { "$($e.Current.ControlType.ProgrammaticName -replace 'ControlType.', '') | $($e.Current.Name)" }
if ($Press) {
  $one = $all | Where-Object { $_.Current.Name -eq $Press -and $_.Current.ControlType -eq [System.Windows.Automation.ControlType]::Button } | Select-Object -First 1
  if (-not $one) { "no button $Press"; exit 4 }
  $one.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); "pressed $Press"
}
