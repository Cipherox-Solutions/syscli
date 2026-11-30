# Lists and switches login programs through StartupApproved, the same switch as Task Manager's Startup tab.
param(
    [ValidateSet('list', 'enable', 'disable')][string]$Action = 'list',
    [string]$Name = '',
    [string]$RegistryRoot = 'HKCU:\Software\Microsoft\Windows\CurrentVersion'
)

. (Join-Path $PSScriptRoot '..\windows_config\lib\common.ps1')

$approvedRoot = "$RegistryRoot\Explorer\StartupApproved"
$entries = New-Object System.Collections.ArrayList

$runKeyPath = "$RegistryRoot\Run"
if (Test-Path -LiteralPath $runKeyPath) {
    foreach ($valueName in (Get-Item -LiteralPath $runKeyPath).GetValueNames()) {
        [void]$entries.Add(@{ Name = $valueName; ApprovedKey = "$approvedRoot\Run"; Source = 'Run key' })
    }
}
# The Startup folder only applies to the real user profile, not to a test registry root.
if ($RegistryRoot -like 'HKCU:\Software\Microsoft\*') {
    foreach ($file in (Get-ChildItem -LiteralPath ([Environment]::GetFolderPath('Startup')) -File | Where-Object { $_.Name -ne 'desktop.ini' })) {
        [void]$entries.Add(@{ Name = $file.Name; ApprovedKey = "$approvedRoot\StartupFolder"; Source = 'Startup folder' })
    }
}

# The first byte of the value is even when enabled, odd when disabled; a missing value means enabled.
function Test-EntryEnabled($Entry) {
    $state = Get-RegistryValueState $Entry.ApprovedKey $Entry.Name
    return (-not $state) -or (($state.value[0] % 2) -eq 0)
}

if ($Action -eq 'list') {
    foreach ($entry in ($entries | Sort-Object { $_.Name })) {
        $stateText = if (Test-EntryEnabled $entry) { 'on ' } else { 'off' }
        Write-Host ("{0} {1,-36} {2}" -f $stateText, $entry.Name, $entry.Source)
    }
    exit 0
}

$matchedEntries = @($entries | Where-Object { $_.Name -eq $Name })
if ($matchedEntries.Count -eq 0) { throw "No startup entry named '$Name'. Run: syscli startup list" }
$firstByte = if ($Action -eq 'enable') { 2 } else { 3 }
foreach ($entry in $matchedEntries) {
    Set-RegistryValue $entry.ApprovedKey $entry.Name ([byte[]](@($firstByte) + @(0) * 11)) 'Binary'
}
Write-Host "$Name $($Action)d. It takes effect at the next login."
