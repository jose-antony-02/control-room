# Adds a "Control Room" shortcut to your Desktop and Start menu.
# Run it once. It does NOT make anything start with Windows.
$tray = Join-Path $PSScriptRoot 'Tray.ps1'
$shell = New-Object -ComObject WScript.Shell
foreach ($dir in [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs')) {
  $lnk = $shell.CreateShortcut((Join-Path $dir 'Control Room.lnk'))
  $lnk.TargetPath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
  $lnk.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$tray`""
  $lnk.WorkingDirectory = $PSScriptRoot
  $lnk.Description = 'Control Room: see what your PC is doing'
  $lnk.IconLocation = "$env:SystemRoot\System32\shell32.dll,22"
  $lnk.Save()
  "Created: $dir\Control Room.lnk"
}
