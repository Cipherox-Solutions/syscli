# Writes .wslconfig: the RAM cap for the Docker VM, swap location, page cache reclaim. Keeps your comments
param([string]$Action, $Settings)

$configPath = Join-Path $env:USERPROFILE '.wslconfig'
$backupPath = Join-Path (Get-StateDirectory) 'wslconfig.original'

if ($Action -eq 'revert') {
    if (-not (Test-Path -LiteralPath $backupPath)) { return }
    Write-Change "$configPath`: restore the original"
    if (Test-IsDryRun) { return }
    Move-Item -LiteralPath $backupPath -Destination $configPath -Force
    Write-Note 'run wsl --shutdown to use it'
    return
}

$lines = New-Object System.Collections.ArrayList
if (Test-Path -LiteralPath $configPath) { [void]$lines.AddRange(@(Get-Content -LiteralPath $configPath)) }

function Set-IniValue([string]$Section, [string]$Name, [string]$Value) {
    $sectionIndex = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i].Trim() -ieq "[$Section]") { $sectionIndex = $i; continue }
        if ($sectionIndex -lt 0) { continue }
        if ($lines[$i] -match '^\s*\[') { break }
        if ($lines[$i] -match "^\s*$([regex]::Escape($Name))\s*=\s*(.*)$") {
            if ($Matches[1].Trim() -ceq $Value) { return }
            Write-Change ".wslconfig $Name`: $($Matches[1].Trim()) -> $Value"
            $lines[$i] = "$Name=$Value"
            return
        }
    }
    Write-Change ".wslconfig $Name`: (absent) -> $Value"
    if ($sectionIndex -lt 0) {
        [void]$lines.Add("[$Section]")
        [void]$lines.Add("$Name=$Value")
    }
    else { $lines.Insert($sectionIndex + 1, "$Name=$Value") }
}

$changesBefore = $CxRunState.PendingChangeCount
Set-IniValue 'wsl2' 'memory' $Settings.memory
Set-IniValue 'wsl2' 'localhostForwarding' $Settings.localhost_forwarding
Set-IniValue 'wsl2' 'swapFile' $Settings.swap_file
Set-IniValue 'experimental' 'autoMemoryReclaim' $Settings.auto_memory_reclaim
if ($CxRunState.PendingChangeCount -eq $changesBefore -or (Test-IsDryRun)) { return }

if ((Test-Path -LiteralPath $configPath) -and -not (Test-Path -LiteralPath $backupPath)) { Copy-Item -LiteralPath $configPath -Destination $backupPath }
Set-Content -LiteralPath $configPath -Value $lines -Encoding ASCII
Write-Note 'run wsl --shutdown to use it (stops Docker for a moment)'
