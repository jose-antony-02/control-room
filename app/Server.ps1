<#
  Control Room server. Pure PowerShell: nothing to install.
  Listens only on this PC (localhost). Only READS information.
  Started by Tray.ps1. You can also run it yourself:  powershell -File Server.ps1 -Port 4040
#>
param([int]$Port = 4040)
$ErrorActionPreference = 'SilentlyContinue'
$root = $PSScriptRoot
$cache = @{}

function Cached($key, $seconds, [scriptblock]$fn) {
  $c = $cache[$key]
  if ($c -and ((Get-Date) - $c.t).TotalSeconds -lt $seconds) { return $c.v }
  $v = & $fn
  $cache[$key] = @{ t = Get-Date; v = $v }
  $v
}

function Get-Live {
  $os  = Get-CimInstance Win32_OperatingSystem
  $cpu = (Get-CimInstance Win32_Processor | Measure-Object LoadPercentage -Average).Average
  [pscustomobject]@{
    host = $env:COMPUTERNAME
    cpu = [int]$cpu
    ramTotalMB = [int]($os.TotalVisibleMemorySize / 1KB)
    ramFreeMB  = [int]($os.FreePhysicalMemory / 1KB)
    threads = [Environment]::ProcessorCount
  }
}

function Get-System {
  $os = Get-CimInstance Win32_OperatingSystem
  $cs = Get-CimInstance Win32_ComputerSystem
  $sticks = @(Get-CimInstance Win32_PhysicalMemory)
  $slots = (Get-CimInstance Win32_PhysicalMemoryArray | Select-Object -First 1).MemoryDevices
  $procs = @(Get-Process | Group-Object ProcessName | ForEach-Object {
    $g = $_.Group; $f = $g | Select-Object -First 1
    [pscustomobject]@{
      name = $_.Name; count = $g.Count
      mb = [int](($g | Measure-Object WorkingSet64 -Sum).Sum / 1MB)
      desc = $f.Description; company = $f.Company
    }
  } | Sort-Object mb -Descending)
  $apps = foreach ($k in 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
                        'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
                        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*') {
    Get-ItemProperty $k | Where-Object { $_.DisplayName -and -not $_.SystemComponent -and -not $_.ParentKeyName } | ForEach-Object {
      [pscustomobject]@{
        name = $_.DisplayName; publisher = $_.Publisher; version = $_.DisplayVersion
        mb = if ($_.EstimatedSize) { [int]($_.EstimatedSize / 1KB) } else { $null }
      }
    }
  }
  $apps = @($apps | Sort-Object name -Unique)
  $startup = @(Get-CimInstance Win32_StartupCommand | ForEach-Object {
    [pscustomobject]@{ name = $_.Name; command = $_.Command }
  })
  $disks = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | ForEach-Object {
    [pscustomobject]@{ drive = $_.DeviceID; totalGB = [int]($_.Size / 1GB); freeGB = [int]($_.FreeSpace / 1GB) }
  })
  $pf = (Get-CimInstance Win32_PageFileUsage | Measure-Object CurrentUsage -Sum).Sum
  $gpu = $null
  if (Get-Command nvidia-smi) {
    $gpu = nvidia-smi --query-gpu=name,memory.used,memory.total,temperature.gpu,utilization.gpu --format=csv,noheader,nounits 2>$null | Select-Object -First 1
  }
  [pscustomobject]@{
    model = "$($cs.Manufacturer) $($cs.Model)"; windows = $os.Caption
    uptimeH = [int]((Get-Date) - $os.LastBootUpTime).TotalHours
    ramSlots = "$($sticks.Count) of $slots"
    pagefileMB = [int]$pf
    gpu = $gpu
    disks = $disks; processes = $procs; apps = $apps; startup = $startup
  }
}

function Get-Features {
  $home1 = $env:USERPROFILE
  [pscustomobject]@{
    claude = Test-Path (Join-Path $home1 '.claude\projects')
    codex  = Test-Path (Join-Path $home1 '.codex\sessions')
    ollama = [bool](Get-Command ollama)
    node   = [bool](Get-Command node)
  }
}

function Get-Ai {
  $names = 'node.exe','claude.exe','ollama.exe','ollama app.exe','python.exe','codex.exe','gemini.exe'
  $filter = ($names | ForEach-Object { "Name='$_'" }) -join ' OR '
  $rows = @(Get-CimInstance Win32_Process -Filter $filter | ForEach-Object {
    [pscustomobject]@{
      name = $_.Name -replace '\.exe$', ''
      mb = [int]($_.WorkingSetSize / 1MB)
      cmd = if ($_.CommandLine) { $_.CommandLine.Substring(0, [Math]::Min(200, $_.CommandLine.Length)) } else { '' }
    }
  } | Sort-Object mb -Descending)
  [pscustomobject]@{
    processes = $rows
    ollamaPs   = if (Get-Command ollama) { (ollama ps 2>&1) -join "`n" } else { $null }
    ollamaList = if (Get-Command ollama) { (ollama list 2>&1) -join "`n" } else { $null }
  }
}

function Get-Usage($days) {
  $js = Join-Path $root 'optional\usage.js'
  if (-not (Get-Command node)) { return [pscustomobject]@{ error = 'needs-node' } }
  $out = & node $js $days --json 2>$null
  if ($out) { $out -join '' | ConvertFrom-Json } else { [pscustomobject]@{ error = 'no-data' } }
}

# Only these buttons exist. They open Windows' own settings pages. Windows asks before changing anything.
$OPEN = @{ apps = 'ms-settings:appsfeatures'; startup = 'ms-settings:startupapps'; storage = 'ms-settings:storagesense'; taskmgr = 'taskmgr' }
$types = @{ '.html' = 'text/html; charset=utf-8'; '.json' = 'application/json; charset=utf-8' }

$logFile = Join-Path $env:LOCALAPPDATA 'ControlRoom\server.log'
function Write-Log($msg) { try { New-Item -ItemType Directory -Force (Split-Path $logFile) | Out-Null; Add-Content $logFile ('{0:yyyy-MM-dd HH:mm:ss}  {1}' -f (Get-Date), $msg) } catch {} }

Write-Log "helper process started (pid $PID), port $Port"
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")
try { $listener.Start(); Write-Log "server listening on port $Port" }
catch { Write-Log "COULD NOT START on port ${Port}: $_"; exit 1 }

function Send($res, $code, $body, $type = 'application/json; charset=utf-8') {
  $bytes = if ($body -is [byte[]]) { $body } else { [Text.Encoding]::UTF8.GetBytes($(if ($body -is [string]) { $body } else { $body | ConvertTo-Json -Depth 6 -Compress })) }
  $res.StatusCode = $code; $res.ContentType = $type
  $res.Headers.Add('Cache-Control', 'no-store')
  $res.OutputStream.Write($bytes, 0, $bytes.Length)
  $res.Close()
}

while ($listener.IsListening) {
  try { $ctx = $listener.GetContext() } catch { Write-Log "GetContext failed: $_"; Start-Sleep -Milliseconds 200; continue }
  $req = $ctx.Request; $res = $ctx.Response
  try {
    # Safety: only answer requests meant for localhost (blocks other websites from poking this server)
    if ($req.Headers['Host'] -ne "localhost:$Port") { Send $res 403 @{ error = 'forbidden' }; continue }
    $path = $req.Url.AbsolutePath
    switch ($path) {
      '/'              { Send $res 200 (Get-Content (Join-Path $root 'ui\index.html') -Raw -Encoding UTF8) $types['.html'] }
      '/logo.svg'      { Send $res 200 (Get-Content (Join-Path $root 'ui\logo.svg') -Raw -Encoding UTF8) 'image/svg+xml' }
      '/logo.png'      { Send $res 200 ([IO.File]::ReadAllBytes((Join-Path $root 'ui\logo.png'))) 'image/png' }
      '/known.json'    { Send $res 200 (Get-Content (Join-Path $root 'data\known-programs.json') -Raw -Encoding UTF8) $types['.json'] }
      '/api/live'      { Send $res 200 (Get-Live) }
      '/api/system'    { Send $res 200 (Cached 'sys' 20 { Get-System }) }
      '/api/features'  { Send $res 200 (Cached 'feat' 60 { Get-Features }) }
      '/api/ai'        { Send $res 200 (Cached 'ai' 10 { Get-Ai }) }
      '/api/usage'     {
        $d = [Math]::Min([int]($req.QueryString['days'] | ForEach-Object { $_ }), 60); if ($d -lt 1) { $d = 7 }
        Send $res 200 (Cached "usage$d" 60 { Get-Usage $d })
      }
      '/api/open'      {
        $origin = $req.Headers['Origin']
        if ($req.HttpMethod -ne 'POST' -or ($origin -and $origin -ne "http://localhost:$Port")) { Send $res 403 @{ error = 'forbidden' }; continue }
        $t = $OPEN[$req.QueryString['what']]
        if (-not $t) { Send $res 400 @{ error = 'not allowed' }; continue }
        Start-Process $t
        Send $res 200 @{ ok = $true }
      }
      default          { Send $res 404 @{ error = 'not found' } }
    }
  } catch {
    Write-Log "request $($req.Url.AbsolutePath) failed: $_"
    try { Send $res 500 @{ error = "$_" } } catch {}
  }
}
