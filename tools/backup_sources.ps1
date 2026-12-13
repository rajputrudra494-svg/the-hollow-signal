<#
.SYNOPSIS
  Copies The Hollow Signal (including Blender sources and Git history) to a
  backup folder, by default the USB stick. Never deletes anything at the
  destination: files removed from the project stay in the backup.

.DESCRIPTION
  .blend files are not in Git (see .gitignore), so this script is their only
  backup besides the laptop. Godot's import cache and builds/ are skipped
  (Godot regenerates the cache; builds are disposable).

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\backup_sources.ps1
  powershell -ExecutionPolicy Bypass -File tools\backup_sources.ps1 -Destination "E:\Backups\TheHollowSignal"
#>
param(
    [string]$Destination = "D:\The Hollow Signal"
)

$source = Split-Path -Parent $PSScriptRoot
$driveRoot = [System.IO.Path]::GetPathRoot($Destination)
if (-not (Test-Path $driveRoot)) {
    Write-Error "Backup drive $driveRoot is not connected."
    exit 1
}

Write-Host "Backing up $source -> $Destination"
# /E copy subfolders (no /MIR: nothing is ever deleted from the backup)
# /XO skip files that are older than the backup copy; /FFT tolerates FAT32 time stamps
robocopy $source $Destination /E /XO /FFT /COPY:DAT /R:2 /W:1 /NP /NFL /NDL `
    /XD (Join-Path $source "game\.godot") (Join-Path $source "builds")
$code = $LASTEXITCODE
if ($code -ge 8) {
    Write-Error "robocopy failed with exit code $code"
    exit $code
}
Write-Host "Backup complete (robocopy exit $code; 0-7 means success)."
exit 0
