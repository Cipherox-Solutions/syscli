# Decrypts the listed data drives: a page file cannot load at boot from a drive that auto-unlocks later
param([string]$Action, $Settings)

if ($Action -eq 'revert') {
    Write-Note 'drives are not re-encrypted automatically: turn BitLocker back on with manage-bde -on, and move the page file off them first'
    return
}

# Shell property values: 1 on, 3 encrypting, 5 suspended, 6 locked; 0 and 2 off, 4 decrypting.
$shell = New-Object -ComObject Shell.Application
foreach ($drive in $Settings.drives) {
    $folder = $shell.NameSpace("${drive}:")
    if (-not $folder) { throw "Drive ${drive}: does not exist" }
    $protection = $folder.Self.ExtendedProperty('System.Volume.BitLockerProtection')
    if ($protection -notin 1, 3, 5, 6) { continue }
    Write-Change "turn BitLocker off on ${drive}: (decrypts in the background)"
    if (Test-IsDryRun) { continue }
    manage-bde -off "${drive}:" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "manage-bde -off ${drive}: failed with exit code $LASTEXITCODE" }
}
