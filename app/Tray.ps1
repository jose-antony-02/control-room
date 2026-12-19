<#
  Control Room: tray launcher.
  A small compass icon by the clock. Its colour shows how full your memory (RAM) is.
  Click it to open Control Room. Close the window and the server stops, so it uses no memory.
  Nothing starts with Windows. Right-click > Quit removes the icon.
  Run with -SelfTest to check that everything works, without showing an icon.
  Problems? Look at the log:  %LOCALAPPDATA%\ControlRoom\tray.log
#>
param([switch]$SelfTest)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing

$here        = $PSScriptRoot
$dataDir     = Join-Path $env:LOCALAPPDATA 'ControlRoom'
$edgeProfile = Join-Path $dataDir 'edge-profile'
$logFile     = Join-Path $dataDir 'tray.log'
$script:server = $null
$script:port   = 0
$script:openedAt = [datetime]::MinValue
$script:useEdge  = $true
$script:startDelay = 0
$script:serverStartedAt = [datetime]::MinValue
$script:slowLogged = $false
New-Item -ItemType Directory -Force $dataDir | Out-Null

function Write-Log($msg) {
  try {
    if ((Test-Path $logFile) -and (Get-Item $logFile).Length -gt 200KB) { Get-Content $logFile -Tail 200 | Set-Content $logFile }
    Add-Content $logFile ('{0:yyyy-MM-dd HH:mm:ss}  {1}' -f (Get-Date), $msg)
  } catch {}
}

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
# Quick check: is something accepting connections on our port? (Never waits more than 0.4 s.)
function Test-Server {
  if (-not $script:port) { return $false }
  $c = New-Object Net.Sockets.TcpClient
  try { $a = $c.BeginConnect('127.0.0.1', [int]$script:port, $null, $null); $ok = $a.AsyncWaitHandle.WaitOne(400) -and $c.Connected; $ok } catch { $false } finally { $c.Close() }
}
# Starts the helper program. It does NOT wait: the window shows a "Starting" page until the helper is ready.
function Start-Server([switch]$ReusePort, [switch]$Wait) {
  if ($script:server -and -not $script:server.HasExited) { return }
  if (-not ($ReusePort -and $script:port)) { $script:port = Get-FreePort }
  $args2 = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$here\Server.ps1`"", '-Port', $script:port)
  if ($script:startDelay -gt 0) { $args2 = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', "`"Start-Sleep $($script:startDelay); & '$here\Server.ps1' -Port $($script:port)`"") }   # test hook
  $script:server = Start-Process powershell -WindowStyle Hidden -PassThru -ArgumentList $args2
  $script:serverStartedAt = Get-Date
  Write-Log "server starting on port $($script:port) (process $($script:server.Id))"
  if ($Wait) {
    for ($i = 0; $i -lt 240 -and -not (Test-Server); $i++) { Start-Sleep -Milliseconds 250 }
    if (Test-Server) { Write-Log 'server is answering' } else { Write-Log 'WARNING: server did not answer within 60 seconds' }
  }
}
function Stop-Server {
  if ($script:server -and -not $script:server.HasExited) { Stop-Process -Id $script:server.Id -Force; Write-Log 'server stopped' }
  $script:server = $null
}
# Finds our app window by its profile folder. This works even if Edge restarts itself and changes process numbers.
function Get-RoomWindows {
  @(Get-CimInstance Win32_Process -Filter "Name='msedge.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -and $_.CommandLine.Contains($edgeProfile) })
}
function Open-Room {
  try {
    $old = Get-RoomWindows
    if ($old.Count -gt 0) {
      if ($script:server -and -not $script:server.HasExited -and (Test-Server)) { Write-Log 'open clicked: window is already open'; return }
      # A window is open, but nothing is behind it (for example left over from an older run). Replace it.
      Write-Log 'found an old window with no working server: closing it and opening a fresh one'
      foreach ($w in $old) { Stop-Process -Id $w.ProcessId -Force -ErrorAction SilentlyContinue }
      Start-Sleep -Milliseconds 1000
    }
    Start-Server
    $url = ([Uri](Join-Path $here 'ui\loading.html')).AbsoluteUri + "?port=$($script:port)"   # encodes spaces in folder names
    $edge = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
    $script:openedAt = Get-Date
    if ($edge) {
      $script:useEdge = $true
      New-Item -ItemType Directory -Force $edgeProfile | Out-Null
      Start-Process $edge -ArgumentList "`"--app=$url`"", "--user-data-dir=`"$edgeProfile`"", '--no-first-run', '--no-default-browser-check'
      Write-Log "window opened (starting page, helper on port $($script:port))"
    } else {
      $script:useEdge = $false     # No Edge: default browser. We can't see that window, so the server stays until Quit.
      Start-Process $url
      Write-Log "opened default browser (starting page, helper on port $($script:port))"
    }
  } catch { Write-Log "ERROR in Open-Room: $_" }
}
function Close-Room {
  try {
    foreach ($w in Get-RoomWindows) { Stop-Process -Id $w.ProcessId -Force -ErrorAction SilentlyContinue }
    Stop-Server
    $script:openedAt = [datetime]::MinValue
    Write-Log 'room closed'
  } catch { Write-Log "ERROR in Close-Room: $_" }
}
# Runs every few seconds while a window has been opened.
function Invoke-Tick {
  if ($script:openedAt -eq [datetime]::MinValue -or -not $script:useEdge) { return }
  $serverAlive = $script:server -and -not $script:server.HasExited
  if ((Get-RoomWindows).Count -gt 0) {
    if (-not $serverAlive) { Write-Log 'window is open but the server is gone: restarting it'; Start-Server -ReusePort }
    elseif (-not $script:slowLogged -and -not (Test-Server) -and ((Get-Date) - $script:serverStartedAt).TotalSeconds -gt 60) { $script:slowLogged = $true; Write-Log 'WARNING: helper is running but not answering after 60 s (PC is very busy?)' }
  } elseif (((Get-Date) - $script:openedAt).TotalSeconds -gt 60) {
    Write-Log 'window was closed: stopping the server'
    Stop-Server; $script:openedAt = [datetime]::MinValue
  }
}

if ($SelfTest) {
  $ok = $true
  function Check($name, $pass, $extra = '') { if (-not $pass) { $script:ok = $false }; "{0,-9} {1} {2}" -f $(if ($pass) { 'OK' } else { 'FAIL' }), $name, $extra }
  Start-Server -Wait
  $base = "http://localhost:$($script:port)"
  $live = Invoke-RestMethod "$base/api/live"
  Check 'live' ($live.ramTotalMB -gt 0) "RAM $($live.ramTotalMB) MB, CPU $($live.cpu)%"
  $sys = Invoke-RestMethod "$base/api/system"
  Check 'system' ($sys.processes.Count -gt 0) "$($sys.processes.Count) programs, $($sys.apps.Count) apps, $($sys.startup.Count) startup items"
  $k = Invoke-RestMethod "$base/known.json"; Check 'known list' ($k.programs.Count -gt 0) "$($k.programs.Count) entries"
  $html = Invoke-WebRequest "$base/" -UseBasicParsing; Check 'page' ($html.StatusCode -eq 200) "$($html.Content.Length) bytes"
  $svg = Invoke-WebRequest "$base/logo.svg" -UseBasicParsing; $png = Invoke-WebRequest "$base/logo.png" -UseBasicParsing
  Check 'logo' ($svg.Headers['Content-Type'] -like 'image/svg*' -and $png.Content.Length -gt 1000 -and $png.Content[1] -eq 80) 'svg and png are served'
  $blocked = $false; try { Invoke-WebRequest "$base/api/live" -Headers @{ Host = 'evil.example' } -UseBasicParsing | Out-Null } catch { $blocked = $true }
  Check 'safety' $blocked 'wrong Host is rejected'
  Stop-Server; Start-Sleep -Milliseconds 500; Check 'stop' (-not (Test-Server)) 'server stops'

  $edgeExe = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
  if ($edgeExe) {
    $edgeProfile = Join-Path $env:TEMP 'cr-selftest-profile'
    Open-Room
    for ($i = 0; $i -lt 240 -and (Get-RoomWindows).Count -eq 0; $i++) { Start-Sleep -Milliseconds 250 }
    Check 'window' ((Get-RoomWindows).Count -gt 0) 'window is found by its profile'
    # The address must reach Edge whole, even when the folder name has spaces (for example "C:\VS Code\...").
    $addr = @(Get-RoomWindows | Where-Object { $_.CommandLine -match '--app=\S*loading\.html\?port=\d+' }).Count
    Check 'address' ($addr -gt 0) ('start page address is intact in: ' + $here)
    $script:openedAt = (Get-Date).AddSeconds(-90)
    Stop-Process -Id $script:server.Id -Force
    # The real tray repeats this check every 4 seconds, so the test repeats it too.
    for ($i = 0; $i -lt 6; $i++) { Start-Sleep -Seconds 1; Invoke-Tick; if (Test-Server) { break } }
    Check 'self-heal' (Test-Server) 'server restarted while the window was open'
    # A window left over from an older run: its server is gone and this tray knows nothing about it.
    Stop-Process -Id $script:server.Id -Force; $script:server = $null; $script:port = 0; $script:openedAt = [datetime]::MinValue
    Start-Sleep -Milliseconds 800
    $before = (Get-RoomWindows | Select-Object -First 1).ProcessId
    Open-Room
    for ($i = 0; $i -lt 240 -and (Get-RoomWindows).Count -eq 0; $i++) { Start-Sleep -Milliseconds 250 }
    for ($i = 0; $i -lt 80 -and -not (Test-Server); $i++) { Start-Sleep -Milliseconds 250 }
    Check 'stale window' ((Test-Server) -and (Get-RoomWindows).Count -gt 0 -and ((Get-RoomWindows | Select-Object -First 1).ProcessId -ne $before)) 'old window replaced, new server answering'
    # Slow start (busy PC): the helper takes 10 s. Open-Room must return at once and the window must still appear.
    Close-Room; Start-Sleep -Seconds 2
    $script:startDelay = 10
    $sw = [Diagnostics.Stopwatch]::StartNew(); Open-Room; $took = $sw.Elapsed.TotalSeconds
    Check 'no freeze' ($took -lt 5) ('Open-Room returned in {0:N1} s while the helper was still starting' -f $took)
    for ($i = 0; $i -lt 240 -and (Get-RoomWindows).Count -eq 0; $i++) { Start-Sleep -Milliseconds 250 }
    Check 'slow start' ((Get-RoomWindows).Count -gt 0 -and -not (Test-Server)) 'window is open before the helper is ready'
    for ($i = 0; $i -lt 160 -and -not (Test-Server); $i++) { Start-Sleep -Milliseconds 250 }
    Check 'slow ready' (Test-Server) 'helper became ready later'
    $script:startDelay = 0
    Close-Room; Start-Sleep -Seconds 2
    Check 'close' ((Get-RoomWindows).Count -eq 0 -and -not (Test-Server)) 'window and server are gone'
    Remove-Item $edgeProfile -Recurse -Force -ErrorAction SilentlyContinue
  } else { "SKIP      window tests (Microsoft Edge not found)" }
  if ($ok) { 'ALL GOOD' } else { 'SOME CHECKS FAILED' }
  return
}

# Only one tray icon at a time
$mutex = New-Object Threading.Mutex($false, 'ControlRoomTray')
if (-not $mutex.WaitOne(0)) { return }
Write-Log '--- tray started ---'

$logoImg = [Drawing.Image]::FromFile((Join-Path $here 'ui\logo.png'))
function New-StatusIcon($color) {
  $bmp = New-Object Drawing.Bitmap 32, 32
  $g = [Drawing.Graphics]::FromImage($bmp); $g.SmoothingMode = 'AntiAlias'; $g.InterpolationMode = 'HighQualityBicubic'
  $g.DrawImage($logoImg, 0, 0, 32, 32)
  # status dot (green / amber / red) in the corner
  $g.FillEllipse([Drawing.Brushes]::White, 17, 17, 15, 15)
  $g.FillEllipse((New-Object Drawing.SolidBrush $color), 19, 19, 11, 11)
  $g.Dispose()
  $h = $bmp.GetHicon(); $icon = [Drawing.Icon]::FromHandle($h).Clone()
  [void][CRNative]::DestroyIcon($h); $bmp.Dispose(); $icon
}
$icons = @{
  ok   = New-StatusIcon ([Drawing.Color]::FromArgb(22, 163, 74))
  warn = New-StatusIcon ([Drawing.Color]::FromArgb(217, 119, 6))
  bad  = New-StatusIcon ([Drawing.Color]::FromArgb(220, 38, 38))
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
$mQuit.add_Click({ Write-Log 'quit clicked'; Close-Room; $tray.Visible = $false; $tray.Dispose(); [Windows.Forms.Application]::Exit() })
$tray.add_MouseClick({ try { if ($args[1].Button -eq 'Left') { Open-Room } } catch { Write-Log "ERROR in click: $_" } })

# Every 4 seconds: update the icon colour and tooltip, and look after the window and server.
$timer = New-Object Windows.Forms.Timer; $timer.Interval = 4000
$timer.add_Tick({
  try {
    $m = [CRNative]::Mem(); $pct = [int]$m.load
    $tray.Icon = if ($pct -ge 85) { $icons.bad } elseif ($pct -ge 65) { $icons.warn } else { $icons.ok }
    $tray.Text = ('Control Room: memory {0}% used ({1:N1} GB free)' -f $pct, ($m.availPhys / 1GB))
    Invoke-Tick
  } catch { Write-Log "ERROR in timer: $_" }
})
$timer.Start()
[Windows.Forms.Application]::Run()
Write-Log '--- tray ended ---'
$mutex.ReleaseMutex()
