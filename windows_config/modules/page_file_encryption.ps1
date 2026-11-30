# Encrypts the page file with a key thrown away at each boot, for page files on unencrypted drives
param([string]$Action, $Settings)

if (-not (Test-IsAdministrator)) {
    Write-Note 'reading this setting needs administrator rights: run win apply to check it'
    return
}

$backupKey = 'fsutil:EncryptPagingFile'
$queryOutput = "$(fsutil behavior query EncryptPagingFile)"
if ($queryOutput -notmatch '=\s*(\d)') { throw "Unexpected fsutil output: $queryOutput" }
$currentValue = $Matches[1]

if ($Action -eq 'revert') {
    $backup = (Get-BackupEntries)[$backupKey]
    if ($null -eq $backup) { return }
    Write-Change "EncryptPagingFile: $currentValue -> $($backup.value)"
    if (Test-IsDryRun) { return }
    fsutil behavior set EncryptPagingFile $backup.value | Out-Null
    Remove-BackupEntry $backupKey
    Request-Reboot
    return
}

if ($currentValue -eq '1') { return }
Write-Change "EncryptPagingFile: $currentValue -> 1"
if (Test-IsDryRun) { return }
Add-BackupEntry $backupKey @{ value = $currentValue }
fsutil behavior set EncryptPagingFile 1 | Out-Null
if ($LASTEXITCODE -ne 0) { throw "fsutil failed with exit code $LASTEXITCODE" }
Request-Reboot
