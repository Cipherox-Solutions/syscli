# Win key alone opens PowerToys Command Palette instead of Start; Win+<key> shortcuts still work
param([string]$Action, $Settings)

# Windows lets no app bind the Win key alone, so a small AutoHotkey script started from the Startup folder does it.
$scriptName = 'cx_syscli_win_key_command_palette.ahk'
$scriptPath = Join-Path ([Environment]::GetFolderPath('Startup')) $scriptName
$backupKey = "file:$scriptPath"

function Get-RunningScriptProcesses {
    return @(Get-CimInstance Win32_Process -Filter "Name LIKE 'AutoHotkey%'" |
        Where-Object { $_.CommandLine -like "*$scriptName*" })
}

if ($Action -eq 'revert') {
    $hasFile = Test-Path -LiteralPath $scriptPath
    $runningProcesses = Get-RunningScriptProcesses
    if ($hasFile -or $runningProcesses.Count -gt 0) { Write-Change "stop and remove $scriptPath" }
    if (Test-IsDryRun) { return }
    foreach ($process in $runningProcesses) { Stop-Process -Id $process.ProcessId -Force }
    if ($hasFile) { Remove-Item -LiteralPath $scriptPath }
    if ((Get-BackupEntries).ContainsKey($backupKey)) { Remove-BackupEntry $backupKey }
    return
}

$autoHotkeyExecutable = @(
    (Join-Path $env:LOCALAPPDATA 'Programs\AutoHotkey\v2\AutoHotkey64.exe'),
    (Join-Path $env:ProgramFiles 'AutoHotkey\v2\AutoHotkey64.exe')
) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $autoHotkeyExecutable) {
    throw 'AutoHotkey v2 is not installed. Install it with: syscli packages install (Utilities group), or: winget install AutoHotkey.AutoHotkey'
}

$commandPaletteSettingsPath = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.CommandPalette_8wekyb3d8bbwe\LocalState\settings.json'
if (-not (Test-Path -LiteralPath $commandPaletteSettingsPath)) {
    Write-Note 'PowerToys Command Palette not found: install PowerToys (Utilities group) and turn Command Palette on'
}

$paletteHotkey = $Settings.palette_hotkey
if (-not $paletteHotkey) { throw 'win_key_command_palette needs palette_hotkey, in AutoHotkey syntax (Win+Alt+Space is "#!{Space}")' }

# A_PriorKey is the last key pressed before the Win release: still Win means Win was pressed alone.
# The dummy vkE8 key press stops Windows from opening Start when Win is released.
$scriptContent = @"
; Written by cx_syscli (scripts/windows/modules/win_key_command_palette.ps1). Changes here are overwritten.
#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon
~LWin::Send "{Blind}{vkE8}"
~RWin::Send "{Blind}{vkE8}"
~LWin Up::OpenPaletteIfWinPressedAlone("LWin")
~RWin Up::OpenPaletteIfWinPressedAlone("RWin")
OpenPaletteIfWinPressedAlone(winKeyName) {
    if (A_PriorKey = winKeyName)
        Send "$paletteHotkey"
}
"@

$currentContent = if (Test-Path -LiteralPath $scriptPath) { Get-Content -LiteralPath $scriptPath -Raw } else { $null }
$isScriptChanged = ($null -eq $currentContent) -or ($currentContent.TrimEnd() -cne $scriptContent.TrimEnd())
$runningProcesses = Get-RunningScriptProcesses

if ($isScriptChanged) {
    Write-Change "$scriptPath`: write (Win opens Command Palette with $paletteHotkey)"
    if (-not (Test-IsDryRun)) {
        Add-BackupEntry $backupKey @{ absent = $true }
        Set-Content -LiteralPath $scriptPath -Value $scriptContent -Encoding UTF8
    }
}

if ($isScriptChanged -or $runningProcesses.Count -eq 0) {
    Write-Change "start $scriptName"
    if (Test-IsDryRun) { return }
    foreach ($process in $runningProcesses) { Stop-Process -Id $process.ProcessId -Force }
    # Started through explorer.exe so it runs unelevated, as it will at login.
    Start-Process -FilePath 'explorer.exe' -ArgumentList "`"$scriptPath`""
}
