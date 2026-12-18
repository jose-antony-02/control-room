<#
  Control Room: tray launcher.
  A small compass icon by the clock. Its colour shows how full your memory (RAM) is.
  Click it to open Control Room. Close the window and the server stops, so it uses no memory.
  Nothing starts with Windows. Right-click > Quit removes the icon.
  Run with -SelfTest to check that everything works, without showing an icon.
#>
param([switch]$SelfTest)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing

$here = $PSScriptRoot
$edgeProfile = Join-Path $env:LOCALAPPDATA 'ControlRoom\edge-profile'
$script:server = $null
$script:win    = $null
$script:port   = 0

Add-Type @"
using System; using System.Runtime.InteropServices;
public class CRNative {
  [StructLayout(LayoutKind.Sequential)] public struct MS { public uint len; public uint load; public ulong totPhys; public ulong availPhys; public ulong totPage; public ulong availPage; public ulong totVirt; public ulong availVirt; public ulong ext; }
  [DllImport("kernel32.dll")] static extern bool GlobalMemoryStatusEx(ref MS s);
  [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr h);
  public static MS Mem() { MS s = new MS(); s.len = (uint)Marshal.SizeOf(typeof(MS)); GlobalMemoryStatusEx(ref s); return s; }
}
"@

function Get-FreePort {
  $l = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback, 0); $l.Start()
  $p = $l.LocalEndpoint.Port; $l.Stop(); $p
}
function Test-Server { try { Invoke-WebRequest "http://localhost:$($script:port)/api/live" -UseBasicParsing -TimeoutSec 2 | Out-Null; $true } catch { $false } }
function Start-Server {
  if ($script:server -and -not $script:server.HasExited) { return }
  $script:port = Get-FreePort
  $script:server = Start-Process powershell -WindowStyle Hidden -PassThru -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$here\Server.ps1`"", '-Port', $script:port
  for ($i = 0; $i -lt 60 -and -not (Test-Server); $i++) { Start-Sleep -Milliseconds 250 }
}
function Stop-Server {
  if ($script:server -and -not $script:server.HasExited) { Stop-Process -Id $script:server.Id -Force }
  $script:server = $null
}

if ($SelfTest) {
  Start-Server
  $base = "http://localhost:$($script:port)"
  $live = Invoke-RestMethod "$base/api/live"
  "live:     RAM {0} MB total, CPU {1}%" -f $live.ramTotalMB, $live.cpu
  $sys = Invoke-RestMethod "$base/api/system"
  "system:   {0} programs, {1} installed apps, {2} startup items, {3} disks" -f $sys.processes.Count, $sys.apps.Count, $sys.startup.Count, $sys.disks.Count
  $f = Invoke-RestMethod "$base/api/features"
  "features: claude=$($f.claude) codex=$($f.codex) ollama=$($f.ollama) node=$($f.node)"
  $k = Invoke-RestMethod "$base/known.json"
  "known:    $($k.programs.Count) explained programs"
  $html = Invoke-WebRequest "$base/" -UseBasicParsing
  "page:     HTTP $($html.StatusCode), $($html.Content.Length) bytes"
  try { Invoke-WebRequest "$base/api/live" -Headers @{ Host = 'evil.example' } -UseBasicParsing | Out-Null; "safety:   FAIL (wrong Host accepted)" } catch { "safety:   wrong Host rejected" }
  Stop-Server; Start-Sleep -Milliseconds 500
  "stopped:  " + (-not (Test-Server))
  return
}

# Only one tray icon at a time
$mutex = New-Object Threading.Mutex($false, 'ControlRoomTray')
if (-not $mutex.WaitOne(0)) { return }

function New-StatusIcon($color) {
  $bmp = New-Object Drawing.Bitmap 32, 32
  $g = [Drawing.Graphics]::FromImage($bmp); $g.SmoothingMode = 'AntiAlias'
  $g.FillEllipse((New-Object Drawing.SolidBrush $color), 1, 1, 30, 30)
  $g.DrawLine((New-Object Drawing.Pen ([Drawing.Color]::White), 3), 16, 16, 24, 6)
  $g.DrawLine((New-Object Drawing.Pen ([Drawing.Color]::FromArgb(200, 255, 255, 255)), 3), 16, 16, 8, 26)
  $g.Dispose()
  $h = $bmp.GetHicon(); $icon = [Drawing.Icon]::FromHandle($h).Clone()
  [void][CRNative]::DestroyIcon($h); $bmp.Dispose(); $icon
}
$icons = @{
  ok   = New-StatusIcon ([Drawing.Color]::FromArgb(22, 163, 74))
  warn = New-StatusIcon ([Drawing.Color]::FromArgb(217, 119, 6))
  bad  = New-StatusIcon ([Drawing.Color]::FromArgb(220, 38, 38))
}

function Open-Room {
  if ($script:win -and -not $script:win.HasExited) { return }
  Start-Server
  $url = "http://localhost:$($script:port)"
  $edge = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
  if ($edge) {
    New-Item -ItemType Directory -Force $edgeProfile | Out-Null
    $script:win = Start-Process $edge -PassThru -ArgumentList "--app=$url", "--user-data-dir=`"$edgeProfile`"", '--no-first-run', '--no-default-browser-check'
  } else { Start-Process $url }   # No Edge: default browser. The server stops at Quit.
}
function Close-Room {
  if ($script:win -and -not $script:win.HasExited) { Stop-Process -Id $script:win.Id -Force }
  $script:win = $null; Stop-Server
}

$tray = New-Object Windows.Forms.NotifyIcon
$tray.Icon = $icons.ok; $tray.Visible = $true; $tray.Text = 'Control Room'
$menu = New-Object Windows.Forms.ContextMenuStrip
$mOpen  = $menu.Items.Add('Open Control Room'); $mOpen.Font = New-Object Drawing.Font($mOpen.Font, 'Bold')
$mClose = $menu.Items.Add('Close Control Room (frees memory)')
[void]$menu.Items.Add('-')
$mQuit  = $menu.Items.Add('Quit (remove this icon)')
$tray.ContextMenuStrip = $menu
$mOpen.add_Click({ Open-Room })
$mClose.add_Click({ Close-Room })
$mQuit.add_Click({ Close-Room; $tray.Visible = $false; $tray.Dispose(); [Windows.Forms.Application]::Exit() })
$tray.add_MouseClick({ if ($_.Button -eq 'Left') { Open-Room } })

# Every 4 seconds: update the icon colour and tooltip. Stop the server once the window is closed.
$timer = New-Object Windows.Forms.Timer; $timer.Interval = 4000
$timer.add_Tick({
  $m = [CRNative]::Mem(); $pct = [int]$m.load
  $tray.Icon = if ($pct -ge 85) { $icons.bad } elseif ($pct -ge 65) { $icons.warn } else { $icons.ok }
  $tray.Text = ('Control Room: memory {0}% used ({1:N1} GB free)' -f $pct, ($m.availPhys / 1GB))
  if ($script:win -and $script:win.HasExited) { $script:win = $null; Stop-Server }
})
$timer.Start()
[Windows.Forms.Application]::Run()
$mutex.ReleaseMutex()
