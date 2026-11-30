# Points local domains at local ports: domains.config.json -> a managed block in the hosts file + the proxy's Caddyfile.
# Lines outside the managed block belong to other projects and are never touched.
param(
    [ValidateSet('plan', 'apply', 'write_hosts')][string]$Action = 'plan',
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) 'domains.config.json'),
    [string]$HostsPath = "$env:SystemRoot\System32\drivers\etc\hosts",
    [string]$GeneratedDirectory = (Join-Path (Split-Path $PSScriptRoot -Parent) '.local\domains'),
    [switch]$SkipProxy
)

. (Join-Path $PSScriptRoot '..\windows_config\lib\common.ps1')

$blockStart = '# cx_syscli domains start'
$blockEnd = '# cx_syscli domains end'

# A target is a published port (4453) or a container on devnet ("my_container:80").
$domainTargets = [ordered]@{}
foreach ($property in (Read-JsonFile $ConfigPath).domains.PSObject.Properties) {
    if ($property.Name -notmatch '^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$') { throw "Invalid domain '$($property.Name)'" }
    $target = "$($property.Value)"
    if ($target -match '^\d+$') { $target = "host.docker.internal:$target" }
    if ($target -notmatch '^[a-zA-Z0-9][a-zA-Z0-9_.-]*:(\d+)$' -or [int]$Matches[1] -lt 1 -or [int]$Matches[1] -gt 65535) {
        throw "Invalid target for $($property.Name): $($property.Value). Use a port, or container:port."
    }
    $domainTargets[$property.Name] = $target
}

$currentHostsLines = @(Get-Content -LiteralPath $HostsPath)
$outsideLines = New-Object System.Collections.ArrayList
$isInsideBlock = $false
foreach ($line in $currentHostsLines) {
    if ($line -eq $blockStart) { $isInsideBlock = $true; continue }
    if ($line -eq $blockEnd) { $isInsideBlock = $false; continue }
    if (-not $isInsideBlock) { [void]$outsideLines.Add($line) }
}
# A name another line already sends to 127.0.0.1 needs no entry here; one sent elsewhere would never reach the proxy.
$domainsForBlock = @()
foreach ($domain in $domainTargets.Keys) {
    $existingLine = $outsideLines | Where-Object { $_ -notmatch '^\s*#' -and $_ -match "(^|\s)$([regex]::Escape($domain))(\s|$)" } | Select-Object -First 1
    if (-not $existingLine) { $domainsForBlock += $domain; continue }
    if ($existingLine -notmatch '^\s*127\.0\.0\.1\s') { throw "$domain points elsewhere in the hosts file: '$existingLine'. Remove that line first." }
}
$desiredHostsLines = @($outsideLines)
if ($domainsForBlock.Count -gt 0) {
    $desiredHostsLines += $blockStart
    foreach ($domain in $domainsForBlock) { $desiredHostsLines += "127.0.0.1 $domain" }
    $desiredHostsLines += $blockEnd
}
$hostsChanged = ($currentHostsLines -join "`n") -cne ($desiredHostsLines -join "`n")

if ($Action -eq 'write_hosts') {
    Set-Content -LiteralPath $HostsPath -Value $desiredHostsLines -Encoding ASCII
    exit 0
}

$caddyLines = @('{', '    auto_https off', '    admin off', '}')
foreach ($domain in $domainTargets.Keys) {
    $caddyLines += ''
    $caddyLines += "http://$domain {"
    $caddyLines += "    reverse_proxy $($domainTargets[$domain])"
    $caddyLines += '}'
}
$caddyfilePath = Join-Path $GeneratedDirectory 'Caddyfile'
$currentCaddyfile = if (Test-Path -LiteralPath $caddyfilePath) { (Get-Content -LiteralPath $caddyfilePath) -join "`n" } else { '' }
$caddyfileChanged = $currentCaddyfile -cne ($caddyLines -join "`n")

foreach ($domain in $domainTargets.Keys) { Write-Host "http://$domain -> $($domainTargets[$domain])" }
if ($Action -eq 'plan') {
    Write-Host "hosts file: $(if ($hostsChanged) { 'would change' } else { 'up to date' })"
    Write-Host "proxy config: $(if ($caddyfileChanged) { 'would change' } else { 'up to date' })"
    exit 0
}

if ($hostsChanged) {
    if (Test-IsAdministrator) { Set-Content -LiteralPath $HostsPath -Value $desiredHostsLines -Encoding ASCII }
    else {
        $exitCode = Invoke-SelfElevated $PSCommandPath "-Action write_hosts -ConfigPath '$ConfigPath' -HostsPath '$HostsPath'"
        if ($exitCode -ne 0) { throw "Updating the hosts file failed with exit code $exitCode" }
    }
    Write-Host 'hosts file updated.'
}

if (-not (Test-Path -LiteralPath $GeneratedDirectory)) { New-Item -ItemType Directory -Path $GeneratedDirectory | Out-Null }
if ($caddyfileChanged) { Set-Content -LiteralPath $caddyfilePath -Value $caddyLines -Encoding ASCII }
if ($SkipProxy) { exit 0 }

$composeFile = Join-Path $PSScriptRoot 'docker-compose.yml'
$ErrorActionPreference = 'Continue'
docker network inspect devnet *> $null
if ($LASTEXITCODE -ne 0) {
    docker network create devnet | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Could not create the devnet network. Is Docker running?' }
}
docker compose -f $composeFile up -d
if ($LASTEXITCODE -ne 0) { throw 'Could not start the proxy. Is Docker running, and is another container already publishing port 80?' }
if ($caddyfileChanged) {
    docker compose -f $composeFile restart proxy
    if ($LASTEXITCODE -ne 0) { throw 'Could not restart the proxy.' }
}
Write-Host 'Domains are live.'
