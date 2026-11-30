# Keeps app settings in git: capture copies them from this machine to app_settings/files, apply copies them back.
# A file that looks like it holds a secret is refused, so credentials cannot reach the repo.
param(
    [ValidateSet('list', 'plan', 'capture', 'apply')][string]$Action = 'plan',
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) 'app_settings.config.json'),
    [string]$StoreDirectory = (Join-Path $PSScriptRoot 'files')
)

. (Join-Path $PSScriptRoot '..\windows_config\lib\common.ps1')

$secretPattern = '(?i)(token|secret|password|passwd|api[_-]?key|authorization|aws_access_key_id|private[_-]?key)\s*["'']?\s*[:=]\s*["'']?[^\s"'',}]{8,}'
if (-not (Test-Path -LiteralPath $StoreDirectory)) { New-Item -ItemType Directory -Path $StoreDirectory | Out-Null }
$backupDirectory = Join-Path (Get-StateDirectory) 'app_settings_backup'

$config = Read-JsonFile $ConfigPath
$CxRunState.IsDryRun = ($Action -eq 'plan')
$failedNames = @()
foreach ($property in $config.files.PSObject.Properties) {
    $name = $property.Name
    $machinePath = [Environment]::ExpandEnvironmentVariables($property.Value.path)
    $storePath = Join-Path $StoreDirectory $name

    if ($Action -eq 'list') {
        Write-Host ("{0} {1,-40} {2}" -f $(if ($property.Value.enabled) { 'on ' } else { 'off' }), $name, $machinePath)
        continue
    }
    if (-not $property.Value.enabled) { continue }

    try {
        $machineExists = Test-Path -LiteralPath $machinePath
        $storeExists = Test-Path -LiteralPath $storePath
        $isSame = $machineExists -and $storeExists -and ((Get-FileHash -LiteralPath $machinePath).Hash -eq (Get-FileHash -LiteralPath $storePath).Hash)
        if ($isSame) { continue }

        if ($Action -eq 'capture') {
            if (-not $machineExists) { Write-Note "$name`: not on this machine, nothing to capture"; continue }
            if ((Get-Content -LiteralPath $machinePath -Raw) -match $secretPattern) { throw "looks like it holds a secret, not captured. Remove it from the file, or set enabled to false." }
            Write-Change "capture $name"
            Copy-Item -LiteralPath $machinePath -Destination $storePath -Force
            continue
        }

        if (-not $storeExists) { Write-Note "$name`: not captured yet, run syscli appsettings capture"; continue }
        Write-Change "$name -> $machinePath"
        if (Test-IsDryRun) { continue }
        # Keeps the first version seen, so a bad apply can be undone by hand.
        $backupPath = Join-Path $backupDirectory $name
        if ($machineExists -and -not (Test-Path -LiteralPath $backupPath)) {
            if (-not (Test-Path -LiteralPath $backupDirectory)) { New-Item -ItemType Directory -Path $backupDirectory | Out-Null }
            Copy-Item -LiteralPath $machinePath -Destination $backupPath
        }
        $machineDirectory = Split-Path $machinePath -Parent
        if (-not (Test-Path -LiteralPath $machineDirectory)) { New-Item -ItemType Directory -Path $machineDirectory -Force | Out-Null }
        Copy-Item -LiteralPath $storePath -Destination $machinePath -Force
    }
    catch {
        $failedNames += $name
        Write-Host "  [failed] $name`: $($_.Exception.Message)" -ForegroundColor Red
    }
}

if ($Action -eq 'list') { exit 0 }
$verb = if (Test-IsDryRun) { 'pending' } else { 'made' }
Write-Host "$($CxRunState.PendingChangeCount) changes $verb."
if ($failedNames.Count -gt 0) { exit 1 }
exit 0
