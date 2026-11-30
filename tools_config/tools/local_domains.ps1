# Applies domains.config.json: hosts file and the proxy on port 80
param($Settings, [string]$Workspace, [string]$Directory)

& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot '..\..\domains_config\apply.ps1') -Action apply
if ($LASTEXITCODE -ne 0) { throw "syscli domains apply failed with exit code $LASTEXITCODE" }
