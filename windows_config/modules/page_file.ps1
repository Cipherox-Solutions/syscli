# Sets a fixed page file per drive from config; revert returns it to Windows-managed
param([string]$Action, $Settings)

$computerSystem = Get-CimInstance Win32_ComputerSystem
$currentFiles = @(Get-CimInstance Win32_PageFileSetting)

# A temporary file means the configured ones are not in use, so the real limit is lower than the config says.
foreach ($usage in @(Get-CimInstance Win32_PageFileUsage)) {
    if ($usage.TempPageFile) { Write-Note "Windows is using a TEMPORARY page file, $($usage.Name) ($($usage.AllocatedBaseSize) MB); the configured files are not active. Restart cleanly; if this stays, Windows cannot load them" }
}

if ($Action -eq 'revert') {
    if ($computerSystem.AutomaticManagedPagefile) { return }
    Write-Change 'page file -> managed by Windows'
    if (Test-IsDryRun) { return }
    $computerSystem | Set-CimInstance -Property @{ AutomaticManagedPagefile = $true }
    Request-Reboot
    return
}

$desiredEntries = @()
foreach ($file in $Settings.files) {
    if (-not (Test-Path -LiteralPath "$($file.drive):\")) {
        throw "Drive $($file.drive): does not exist. Override page_file in .local\windows_config.json for this machine."
    }
    if ($file.initial_mb -gt $file.max_mb) { throw "Drive $($file.drive): initial_mb is above max_mb" }
    $desiredEntries += "$($file.drive):\pagefile.sys $($file.initial_mb) $($file.max_mb)".ToLower()
}

if ($computerSystem.AutomaticManagedPagefile) {
    Write-Change 'page file: managed by Windows -> fixed sizes'
    Request-Reboot
    if (-not (Test-IsDryRun)) { $computerSystem | Set-CimInstance -Property @{ AutomaticManagedPagefile = $false } }
}

# The registry value directly: WMI refuses to create entries for this class on this machine.
$memoryManagementPath = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'
$currentEntries = @((Get-RegistryValueState $memoryManagementPath 'PagingFiles').value | ForEach-Object { $_.ToLower() } | Sort-Object)
if (($currentEntries -join '|') -ceq (($desiredEntries | Sort-Object) -join '|')) { return }

Write-Change "page files: $($currentEntries -join ', ') -> $($desiredEntries -join ', ')"
Request-Reboot
if (Test-IsDryRun) { return }
Set-ItemProperty -LiteralPath $memoryManagementPath -Name 'PagingFiles' -Value ([string[]]$desiredEntries) -Type MultiString
