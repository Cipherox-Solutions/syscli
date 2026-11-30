# Read-only health report. Exit code 1 when a problem is found, so scripts can use it.
. (Join-Path $PSScriptRoot '..\windows_config\lib\common.ps1')
$ErrorActionPreference = 'Continue'

$problemCount = 0
function Write-Check([bool]$IsOk, [string]$Text) {
    if ($IsOk) { Write-Host "  ok    $Text" }
    else { Write-Host "  PROBLEM  $Text" -ForegroundColor Red; $script:problemCount++ }
}

$operatingSystem = Get-CimInstance Win32_OperatingSystem
$freeRamGb = [math]::Round($operatingSystem.FreePhysicalMemory / 1MB, 1)
$totalRamGb = [math]::Round($operatingSystem.TotalVisibleMemorySize / 1MB, 1)
$freeCommitGb = [math]::Round($operatingSystem.FreeVirtualMemory / 1MB, 1)
$totalCommitGb = [math]::Round($operatingSystem.TotalVirtualMemorySize / 1MB, 1)

Write-Host 'Memory'
Write-Check ($freeRamGb -ge 1) "free RAM $freeRamGb of $totalRamGb GB"
Write-Check ($freeCommitGb -ge 3) "free commit $freeCommitGb of $totalCommitGb GB"
foreach ($process in (Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 5)) {
    Write-Host ("        {0,-24} {1} MB" -f $process.ProcessName, [math]::Round($process.WorkingSet64 / 1MB))
}

Write-Host 'Page file'
$activeFiles = @(Get-CimInstance Win32_PageFileUsage)
$configuredNames = @(Get-CimInstance Win32_PageFileSetting | ForEach-Object { $_.Name.ToUpper() })
foreach ($file in $activeFiles) {
    Write-Check (-not $file.TempPageFile) "$($file.Name) $($file.AllocatedBaseSize) MB, used $($file.CurrentUsage) MB$(if ($file.TempPageFile) { ', TEMPORARY' })"
}
foreach ($name in $configuredNames) {
    $isActive = @($activeFiles | Where-Object { $_.Name.ToUpper() -eq $name }).Count -gt 0
    Write-Check $isActive "configured $name is $(if ($isActive) { 'active' } else { 'NOT active' })"
}

Write-Host 'Disks'
foreach ($volume in (Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' })) {
    $freeGb = [math]::Round($volume.SizeRemaining / 1GB)
    Write-Check ($freeGb -ge 10) "$($volume.DriveLetter): $freeGb GB free of $([math]::Round($volume.Size / 1GB))"
}

Write-Host 'Docker'
# In a job with a timeout: a hung Docker Desktop blocks the CLI forever, and that is what this must report.
$dockerJob = Start-Job { docker version --format '{{.Server.Version}}' 2>$null }
$dockerVersion = if (Wait-Job $dockerJob -Timeout 15) { Receive-Job $dockerJob } else { $null }
Remove-Job $dockerJob -Force
Write-Check ([bool]$dockerVersion) $(if ($dockerVersion) { "engine $dockerVersion" } else { 'engine not answering within 15 seconds' })
if ($dockerVersion) {
    Write-Host "        containers running: $(@(docker ps -q).Count)"
    $vmProcess = Get-Process vmmemWSL -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($vmProcess) { Write-Host "        VM memory: $([math]::Round($vmProcess.WorkingSet64 / 1GB, 1)) GB" }
}

Write-Host 'Crashes in the last 7 days'
$crashes = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 41, 1001; StartTime = (Get-Date).AddDays(-7) } -ErrorAction SilentlyContinue)
Write-Check ($crashes.Count -eq 0) "$($crashes.Count) unclean restarts or bugchecks"
foreach ($crash in ($crashes | Select-Object -First 5)) { Write-Host "        $($crash.TimeCreated) event $($crash.Id)" }

Write-Host 'Windows config'
$pendingLine = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot '..\windows_config\run.ps1') -Action plan | Where-Object { "$_" -match 'changes pending' }
Write-Check ("$pendingLine" -match '^0 ') "$pendingLine"

Write-Host ''
Write-Host "$problemCount problems."
if ($problemCount -gt 0) { exit 1 }
exit 0
