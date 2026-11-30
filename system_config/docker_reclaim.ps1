# Gives the Docker VM's page cache back to Windows. Harmless to running containers.
. (Join-Path $PSScriptRoot '..\windows_config\lib\common.ps1')
$ErrorActionPreference = 'Continue'

function Get-VmMemoryGb {
    $process = Get-Process vmmemWSL -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $process) { throw 'vmmemWSL is not running: Docker is not up' }
    return [math]::Round($process.WorkingSet64 / 1GB, 1)
}

$before = Get-VmMemoryGb
wsl -d docker-desktop -e sh -c "sync; echo 3 > /proc/sys/vm/drop_caches"
if ($LASTEXITCODE -ne 0) { throw "Dropping the cache failed with exit code $LASTEXITCODE" }
Write-Host "Docker VM memory: $before GB -> $(Get-VmMemoryGb) GB"
