# Keeps big folders off C: links.config.json says where each folder lives, a junction keeps the old path working.
param(
    [ValidateSet('plan', 'apply')][string]$Action = 'plan',
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) 'links.config.json')
)

. (Join-Path $PSScriptRoot '..\windows_config\lib\common.ps1')
$CxRunState.IsDryRun = ($Action -eq 'plan')

foreach ($link in (Read-JsonFile $ConfigPath).links) {
    if (-not $link.enabled) { continue }
    $from = [Environment]::ExpandEnvironmentVariables($link.from)
    $to = [Environment]::ExpandEnvironmentVariables($link.to)

    if (-not (Test-Path -LiteralPath ([IO.Path]::GetPathRoot($to)))) { throw "$from`: target drive for $to does not exist" }

    $existing = Get-Item -LiteralPath $from -Force -ErrorAction SilentlyContinue
    if ($existing -and $existing.LinkType) {
        if (@($existing.Target) -contains $to) { continue }
        throw "$from already links to $($existing.Target), not $to. Remove that link first."
    }
    if ($existing -and -not $existing.PSIsContainer) { throw "$from is a file, not a folder" }

    if ($existing) { Write-Change "move $from to $to and link it" } else { Write-Change "link $from -> $to" }
    if (Test-IsDryRun) { continue }

    if (-not (Test-Path -LiteralPath $to)) { New-Item -ItemType Directory -Path $to | Out-Null }
    if ($existing) {
        # Exit codes below 8 mean success. A file in use fails the move and the folder stays where it is.
        robocopy $from $to /E /MOVE /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
        if ($LASTEXITCODE -ge 8) { throw "Moving $from failed (robocopy $LASTEXITCODE). Close the programs using it; files already moved are in $to." }
        if (Test-Path -LiteralPath $from) { throw "$from still exists after the move. Close the programs using it and run again." }
    }
    New-Item -ItemType Junction -Path $from -Target $to | Out-Null
}

$verb = if (Test-IsDryRun) { 'pending' } else { 'made' }
Write-Host "$($CxRunState.PendingChangeCount) changes $verb."
