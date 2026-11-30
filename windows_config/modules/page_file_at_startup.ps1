# Startup task that creates configured page files Windows failed to load at boot
param([string]$Action, $Settings)

# SYSTEM tasks are invisible without elevation, so a plain plan would always report it missing.
if (-not (Test-IsAdministrator)) {
    Write-Note 'checking this task needs administrator rights: run win apply to check it'
    return
}

$taskName = 'cx_syscli_page_files'
$scriptPath = (Resolve-Path (Join-Path $PSScriptRoot '..\lib\create_missing_page_files.ps1')).Path
$arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`""
$task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue

if ($Action -eq 'revert') {
    if (-not $task) { return }
    Write-Change "remove startup task $taskName"
    if (-not (Test-IsDryRun)) { Unregister-ScheduledTask -TaskName $taskName -Confirm:$false }
    return
}

if ($task -and $task.Actions[0].Arguments -eq $arguments) { return }
Write-Change "startup task $taskName"
if (Test-IsDryRun) { return }
Register-ScheduledTask -TaskName $taskName -Force `
    -Action (New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $arguments) `
    -Trigger (New-ScheduledTaskTrigger -AtStartup) `
    -Principal (New-ScheduledTaskPrincipal -UserId 'SYSTEM' -RunLevel Highest) `
    -Settings (New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries) | Out-Null
