# Shared helpers for windows_config modules and env_config. Dot-source this file.
$ErrorActionPreference = 'Stop'

# A hashtable, not $script: variables: inside a module, $script: means the module's own scope.
$CxRunState = @{
    IsDryRun           = $false
    CurrentModuleName  = ''
    PendingChangeCount = 0
    RebootRequired     = $false
    SignOutRequired    = $false
    BackupEntries      = $null
}

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    return ([Security.Principal.WindowsPrincipal]$identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Test-IsDryRun { return $CxRunState.IsDryRun }
function Request-Reboot { $CxRunState.RebootRequired = $true }
function Request-SignOut { $CxRunState.SignOutRequired = $true }

function Write-Change([string]$Description) {
    $CxRunState.PendingChangeCount++
    $prefix = if ($CxRunState.IsDryRun) { 'would change' } else { 'changed' }
    Write-Host "  [$prefix] $Description" -ForegroundColor Yellow
}

function Write-Note([string]$Description) {
    Write-Host "  [note] $Description" -ForegroundColor DarkGray
}

function Get-StateDirectory {
    $directory = if ($env:CX_SYSCLI_STATE_DIR) { $env:CX_SYSCLI_STATE_DIR } else { Join-Path $env:LOCALAPPDATA 'cx_syscli' }
    if (-not (Test-Path -LiteralPath $directory)) { New-Item -ItemType Directory -Path $directory | Out-Null }
    return $directory
}

function Get-BackupPath { return Join-Path (Get-StateDirectory) 'windows_backup.json' }

function Get-BackupEntries {
    if ($null -ne $CxRunState.BackupEntries) { return $CxRunState.BackupEntries }
    $CxRunState.BackupEntries = @{}
    $backupPath = Get-BackupPath
    if (Test-Path -LiteralPath $backupPath) {
        $stored = Get-Content -LiteralPath $backupPath -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($property in $stored.PSObject.Properties) { $CxRunState.BackupEntries[$property.Name] = $property.Value }
    }
    return $CxRunState.BackupEntries
}

function Save-BackupEntries {
    ConvertTo-Json -InputObject (Get-BackupEntries) -Depth 5 | Set-Content -LiteralPath (Get-BackupPath) -Encoding UTF8
}

# Keeps only the first value seen, so revert restores the state from before cx_syscli touched it.
function Add-BackupEntry([string]$Key, [hashtable]$Entry) {
    $entries = Get-BackupEntries
    if ($entries.ContainsKey($Key)) { return }
    $Entry['module'] = $CxRunState.CurrentModuleName
    $entries[$Key] = [pscustomobject]$Entry
    Save-BackupEntries
}

function Remove-BackupEntry([string]$Key) {
    (Get-BackupEntries).Remove($Key)
    Save-BackupEntries
}

function Test-ModuleHasBackup([string]$ModuleName) {
    foreach ($entry in (Get-BackupEntries).Values) {
        if ($entry.module -eq $ModuleName) { return $true }
    }
    return $false
}

function Get-RegistryValueState([string]$Path, [string]$Name) {
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    $registryName = if ($Name -eq '(default)') { '' } else { $Name }
    $key = Get-Item -LiteralPath $Path
    if ($key.GetValueNames() -notcontains $registryName) { return $null }
    return @{
        kind  = $key.GetValueKind($registryName).ToString()
        value = $key.GetValue($registryName, $null, 'DoNotExpandEnvironmentNames')
    }
}

function Format-RegistryValue($Value) {
    if ($Value -is [array]) { return ($Value -join ',') }
    return "$Value"
}

function Set-RegistryValue([string]$Path, [string]$Name, $Value, [string]$Kind) {
    if (-not (Test-Path -LiteralPath $Path)) { New-Item -Path $Path -Force | Out-Null }
    if ($Kind -eq 'Binary') { $Value = [byte[]]$Value }
    New-ItemProperty -LiteralPath $Path -Name $Name -Value $Value -PropertyType $Kind -Force | Out-Null
}

# Also drops the key once empty: for some tweaks the key's existence is the setting.
function Remove-RegistryValue([string]$Path, [string]$Name) {
    $registryName = if ($Name -eq '(default)') { '' } else { $Name }
    $key = (Get-Item -LiteralPath $Path).OpenSubKey('', $true)
    $key.DeleteValue($registryName)
    $isEmpty = ($key.ValueCount -eq 0) -and ($key.SubKeyCount -eq 0)
    $key.Close()
    if ($isEmpty) { Remove-Item -LiteralPath $Path }
}

# Entries: @{ Path; Name; Value; Kind = DWord by default }. Only values that really change get a backup.
function Invoke-RegistryTweak([string]$Action, [object[]]$Entries) {
    foreach ($entry in $Entries) {
        $kind = if ($entry.Kind) { $entry.Kind } else { 'DWord' }
        $label = "$($entry.Path)\$($entry.Name)"
        $backupKey = "reg:$label"
        $state = Get-RegistryValueState $entry.Path $entry.Name
        $currentText = if ($state) { Format-RegistryValue $state.value } else { '(absent)' }

        if ($Action -eq 'apply') {
            $desiredText = Format-RegistryValue $entry.Value
            if ($state -and ($currentText -ceq $desiredText)) { continue }
            Write-Change "$label`: $currentText -> $desiredText"
            if ($CxRunState.IsDryRun) { continue }
            if ($state) { Add-BackupEntry $backupKey @{ kind = $state.kind; value = $state.value } }
            else { Add-BackupEntry $backupKey @{ absent = $true } }
            Set-RegistryValue $entry.Path $entry.Name $entry.Value $kind
        }
        else {
            $backup = (Get-BackupEntries)[$backupKey]
            if ($null -eq $backup) { continue }
            $restoredText = if ($backup.absent) { '(absent)' } else { Format-RegistryValue $backup.value }
            Write-Change "$label`: $currentText -> $restoredText"
            if ($CxRunState.IsDryRun) { continue }
            if ($backup.absent) {
                if ($state) { Remove-RegistryValue $entry.Path $entry.Name }
            }
            else { Set-RegistryValue $entry.Path $entry.Name $backup.value $backup.kind }
            Remove-BackupEntry $backupKey
        }
    }
}

function Invoke-ServiceTweak([string]$Action, [string[]]$ServiceNames) {
    foreach ($serviceName in $ServiceNames) {
        $service = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
        if (-not $service) { Write-Note "service $serviceName not on this machine"; continue }
        $backupKey = "svc:$serviceName"
        if ($Action -eq 'apply') {
            if ($service.StartType -eq 'Disabled') { continue }
            Write-Change "service $serviceName`: $($service.StartType) -> Disabled"
            if ($CxRunState.IsDryRun) { continue }
            Add-BackupEntry $backupKey @{ start_type = $service.StartType.ToString() }
            Stop-Service -Name $serviceName -Force
            Set-Service -Name $serviceName -StartupType Disabled
        }
        else {
            $backup = (Get-BackupEntries)[$backupKey]
            if ($null -eq $backup) { continue }
            Write-Change "service $serviceName`: Disabled -> $($backup.start_type)"
            if ($CxRunState.IsDryRun) { continue }
            Set-Service -Name $serviceName -StartupType $backup.start_type
            Remove-BackupEntry $backupKey
        }
    }
}

# Task paths look like '\Microsoft\Windows\Feedback\Siuf\DmClient'.
function Invoke-ScheduledTaskTweak([string]$Action, [string[]]$TaskPaths) {
    foreach ($taskPath in $TaskPaths) {
        $folder = (Split-Path $taskPath -Parent).TrimEnd('\') + '\'
        $name = Split-Path $taskPath -Leaf
        $task = Get-ScheduledTask -TaskPath $folder -TaskName $name -ErrorAction SilentlyContinue
        if (-not $task) { Write-Note "task $taskPath not on this machine"; continue }
        $backupKey = "task:$taskPath"
        if ($Action -eq 'apply') {
            if ($task.State -eq 'Disabled') { continue }
            Write-Change "task $taskPath`: $($task.State) -> Disabled"
            if ($CxRunState.IsDryRun) { continue }
            Add-BackupEntry $backupKey @{ enabled = $true }
            Disable-ScheduledTask -TaskPath $folder -TaskName $name | Out-Null
        }
        else {
            if ($null -eq (Get-BackupEntries)[$backupKey]) { continue }
            Write-Change "task $taskPath`: Disabled -> enabled"
            if ($CxRunState.IsDryRun) { continue }
            Enable-ScheduledTask -TaskPath $folder -TaskName $name | Out-Null
            Remove-BackupEntry $backupKey
        }
    }
}

# Re-runs a script elevated. UAC opens a separate window, so its output goes through a log the caller prints.
function Invoke-SelfElevated([string]$ScriptPath, [string]$ArgumentText) {
    $logPath = Join-Path (Get-StateDirectory) 'last_elevated_run.log'
    if (Test-Path -LiteralPath $logPath) { Remove-Item -LiteralPath $logPath }
    $command = "& '$ScriptPath' $ArgumentText *> '$logPath'; exit `$LASTEXITCODE"
    $encodedCommand = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($command))
    $arguments = "-NoProfile -ExecutionPolicy Bypass -EncodedCommand $encodedCommand"
    try {
        $process = Start-Process powershell.exe -Verb RunAs -Wait -PassThru -WindowStyle Hidden -ArgumentList $arguments
    }
    catch {
        throw "Administrator approval was declined, nothing was changed: $($_.Exception.Message)"
    }
    if (Test-Path -LiteralPath $logPath) { Get-Content -LiteralPath $logPath | ForEach-Object { Write-Host $_ } }
    return $process.ExitCode
}

function Add-UserPathEntry([string]$Entry) {
    $state = Get-RegistryValueState 'HKCU:\Environment' 'Path'
    $currentPath = if ($state) { "$($state.value)" } else { '' }
    if (($currentPath -split ';') -contains $Entry) { return }
    Write-Change "PATH add $Entry"
    if (-not $CxRunState.IsDryRun) { Set-RegistryValue 'HKCU:\Environment' 'Path' (($currentPath.TrimEnd(';'), $Entry) -join ';').TrimStart(';') 'ExpandString' }
}

function Read-JsonFile([string]$Path) {
    try { return Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json }
    catch { throw "Invalid JSON in $Path`: $($_.Exception.Message)" }
}
