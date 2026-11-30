# Removes startup entries matching the name patterns in config, e.g. dead Edge auto-launch leftovers
param([string]$Action, $Settings)

$runKeyPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'

if ($Action -eq 'revert') {
    foreach ($backupKey in @((Get-BackupEntries).Keys | Where-Object { $_ -like 'run:*' })) {
        $name = $backupKey.Substring(4)
        Write-Change "restore startup entry $name"
        if (Test-IsDryRun) { continue }
        Set-RegistryValue $runKeyPath $name (Get-BackupEntries)[$backupKey].value 'String'
        Remove-BackupEntry $backupKey
    }
    return
}

$runKey = Get-Item -LiteralPath $runKeyPath
foreach ($name in $runKey.GetValueNames()) {
    if (-not ($Settings.remove_name_patterns | Where-Object { $name -like $_ })) { continue }
    Write-Change "remove startup entry $name"
    if (Test-IsDryRun) { continue }
    Add-BackupEntry "run:$name" @{ value = $runKey.GetValue($name) }
    Remove-ItemProperty -LiteralPath $runKeyPath -Name $name
}
