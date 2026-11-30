# Engine: reads config/windows.json (plus the optional .local/windows.json) and runs modules/<name>.ps1.
# config/windows.json is the truth: an enabled module is applied, a disabled one that was applied gets reverted.
param(
    [ValidateSet('list', 'plan', 'apply', 'revert')][string]$Action = 'plan',
    [string]$Only = ''
)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

$moduleDirectory = Join-Path $PSScriptRoot 'modules'
$repositoryRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$config = Read-JsonFile (Join-Path $repositoryRoot 'config\windows.json')

# Per-machine overrides, e.g. page file drives. Replaces whole module entries.
$localConfigPath = Join-Path $repositoryRoot '.local\windows.json'
# The file was named windows_config.json before v0.2.0; ignoring it would silently drop this machine's overrides.
if (Test-Path -LiteralPath (Join-Path $repositoryRoot '.local\windows_config.json')) {
    throw "Rename .local\windows_config.json to .local\windows.json: per-machine overrides are read from the new name."
}
if (Test-Path -LiteralPath $localConfigPath) {
    foreach ($property in (Read-JsonFile $localConfigPath).modules.PSObject.Properties) {
        $config.modules | Add-Member -NotePropertyName $property.Name -NotePropertyValue $property.Value -Force
    }
}

$moduleFiles = @{}
Get-ChildItem -LiteralPath $moduleDirectory -Filter '*.ps1' | ForEach-Object { $moduleFiles[$_.BaseName] = $_.FullName }
$configuredNames = @($config.modules.PSObject.Properties.Name)
foreach ($name in $configuredNames) {
    if (-not $moduleFiles.ContainsKey($name)) { throw "config/windows.json lists '$name' but modules\$name.ps1 does not exist" }
}
foreach ($name in $moduleFiles.Keys) {
    if ($configuredNames -notcontains $name) { throw "modules\$name.ps1 is not listed in config/windows.json" }
}

$selectedNames = @($Only -split ',' | Where-Object { $_ })
foreach ($name in $selectedNames) {
    if ($configuredNames -notcontains $name) { throw "Unknown module '$name'. Run: syscli win list" }
}

if ($Action -eq 'list') {
    foreach ($name in $configuredNames) {
        $state = if ($config.modules.$name.enabled) { 'on ' } else { 'off' }
        $description = (Get-Content -LiteralPath $moduleFiles[$name] -TotalCount 1) -replace '^#\s*', ''
        Write-Host ("{0} {1,-28} {2}" -f $state, $name, $description)
    }
    exit 0
}

if ($Action -ne 'plan' -and -not (Test-IsAdministrator)) {
    $argumentText = "-Action $Action"
    if ($Only) { $argumentText += " -Only '$Only'" }
    exit (Invoke-SelfElevated $PSCommandPath $argumentText)
}

$CxRunState.IsDryRun = ($Action -eq 'plan')

if ($Action -eq 'apply' -and $config.restore_point) {
    try {
        Enable-ComputerRestore -Drive "$env:SystemDrive\"
        Checkpoint-Computer -Description 'cx_syscli win apply' -RestorePointType MODIFY_SETTINGS -WarningAction SilentlyContinue
        Write-Host 'Restore point requested (Windows keeps at most one per 24 hours).'
    }
    catch {
        throw "Could not create a restore point: $($_.Exception.Message). Fix it, or set restore_point to false in config/windows.json."
    }
}

$failedModules = @()
foreach ($name in $configuredNames) {
    if ($selectedNames.Count -gt 0 -and $selectedNames -notcontains $name) { continue }

    $settings = $config.modules.$name
    if ($Action -eq 'revert') { $moduleAction = 'revert' }
    elseif ($settings.enabled -or $selectedNames.Count -gt 0) { $moduleAction = 'apply' }
    elseif (Test-ModuleHasBackup $name) { $moduleAction = 'revert' }
    else { continue }

    Write-Host "$name ($moduleAction)" -ForegroundColor Cyan
    $CxRunState.CurrentModuleName = $name
    try {
        & $moduleFiles[$name] -Action $moduleAction -Settings $settings
    }
    catch {
        $failedModules += $name
        Write-Host "  [failed] $($_.Exception.Message)" -ForegroundColor Red
    }
}

Write-Host ''
$verb = if ($CxRunState.IsDryRun) { 'pending' } else { 'made' }
Write-Host "$($CxRunState.PendingChangeCount) changes $verb."
if ($CxRunState.SignOutRequired) { Write-Host 'Sign out and back in for desktop and taskbar changes to show.' }
if ($CxRunState.RebootRequired) { Write-Host 'Reboot required.' -ForegroundColor Yellow }
if ($failedModules.Count -gt 0) {
    Write-Host "Failed modules: $($failedModules -join ', ')" -ForegroundColor Red
    exit 1
}
exit 0
