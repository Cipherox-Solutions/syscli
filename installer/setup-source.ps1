# Rebuilds a machine: packages, dev tools, git, SSH, WSL, syscli on PATH, env vars, Windows settings.
# Safe to re-run: everything already in place is skipped. -Yes answers every question with its default.
param([switch]$Yes)

$scriptPath = $MyInvocation.MyCommand.Path
$repositoryRoot = Split-Path (Split-Path -Parent $scriptPath) -Parent
. (Join-Path $repositoryRoot 'scripts\lib\common.ps1')
$ErrorActionPreference = 'Continue'

if (-not (Test-IsAdministrator)) {
    $argumentText = "-ExecutionPolicy Bypass -File `"$scriptPath`""
    if ($Yes) { $argumentText += ' -Yes' }
    Start-Process powershell.exe -Verb RunAs -ArgumentList $argumentText
    exit
}

$failures = New-Object System.Collections.ArrayList

function Confirm-Step([string]$Question) {
    if ($Yes) { return $true }
    return (Read-Host "$Question (y/n) default:y") -ne 'n'
}

function Update-SessionPath {
    $env:Path = @(
        [Environment]::GetEnvironmentVariable('Path', 'Machine')
        [Environment]::GetEnvironmentVariable('Path', 'User')
        "$env:ProgramData\chocolatey\bin"
    ) -join ';'
}

function Invoke-Step([string]$Label, [scriptblock]$Command) {
    & $Command
    if ($LASTEXITCODE -ne 0) { [void]$failures.Add("$Label (exit code $LASTEXITCODE)") }
}

if (-not (Get-Command choco -ErrorAction SilentlyContinue)) {
    Write-Host '[Installing Chocolatey]'
    Set-ExecutionPolicy Bypass -Scope Process -Force
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072
    Invoke-Expression ((New-Object Net.WebClient).DownloadString('https://community.chocolatey.org/install.ps1'))
    Update-SessionPath
}

# -----------------------------
# syscli first: everything after this, and every later change, goes through it
# -----------------------------
if (-not (Get-Command php -ErrorAction SilentlyContinue)) {
    Invoke-Step 'choco php' { choco install -y php }
    Update-SessionPath
}
# syscli's PHP dependencies need mbstring, and Composer needs openssl for https.
$phpIniPath = (& php -r 'echo php_ini_loaded_file();')
$loadedExtensions = & php -m
foreach ($extension in @('mbstring', 'openssl')) {
    if ($loadedExtensions -contains $extension) { continue }
    if (-not $phpIniPath) { [void]$failures.Add("php has no php.ini, so $extension cannot be turned on"); continue }
    (Get-Content -LiteralPath $phpIniPath) -replace "^;\s*extension\s*=\s*$extension\s*$", "extension=$extension" | Set-Content -LiteralPath $phpIniPath
}
if (-not (Get-Command composer -ErrorAction SilentlyContinue)) {
    Invoke-Step 'choco composer' { choco install -y composer }
    Update-SessionPath
}
Invoke-Step 'composer install' { composer install --no-dev --no-interaction --no-progress -d $repositoryRoot }
Add-UserPathEntry $repositoryRoot
Update-SessionPath
Invoke-Step 'syscli check' { & (Join-Path $repositoryRoot 'syscli.bat') win list | Out-Null }
if ($failures.Count -eq 0) { Write-Host "syscli is ready: open a new terminal and run syscli help" -ForegroundColor Green }

# -----------------------------
# Packages: apps and CLI tools from config/packages.json
# -----------------------------
$packagesArguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $repositoryRoot 'scripts\packages\apply.ps1'), '-Action', 'setup')
if ($Yes) { $packagesArguments += '-Yes' }
Invoke-Step 'packages' { & powershell @packagesArguments }
Update-SessionPath

if (Confirm-Step 'Install WSL (Ubuntu)?') {
    wsl --status *> $null
    if ($LASTEXITCODE -ne 0) { Invoke-Step 'wsl' { wsl --install -d Ubuntu --no-launch } } else { Write-Host '  WSL already installed' }
}

# Git and SSH need answers from a person, so -Yes leaves them for later instead of guessing.
if (Get-Command git -ErrorAction SilentlyContinue) {
    if (-not (git config --global user.name) -and -not $Yes) {
        git config --global user.name (Read-Host 'Git name')
        git config --global user.email (Read-Host 'Git email')
    }
    $sshKeyPath = Join-Path $env:USERPROFILE '.ssh\id_ed25519'
    $gitEmail = git config --global user.email
    if (-not (Test-Path -LiteralPath $sshKeyPath) -and -not $Yes -and (Confirm-Step 'Generate SSH key?')) {
        ssh-keygen -t ed25519 -C "$gitEmail" -f "$sshKeyPath"
    }
}

# -----------------------------
# Config-driven steps
# -----------------------------
Write-Host "`n[Folder links]"
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repositoryRoot 'scripts\links\apply.ps1') -Action plan
if (Confirm-Step 'Apply config/links.json?') {
    Invoke-Step 'links apply' { & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repositoryRoot 'scripts\links\apply.ps1') -Action apply }
}

Write-Host "`n[Tools]"
$toolsArguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $repositoryRoot 'scripts\tools\run.ps1'), '-Action', 'setup')
if ($Yes) { $toolsArguments += '-Yes' }
Invoke-Step 'tools setup' { & powershell @toolsArguments }

Write-Host "`n[App settings]"
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repositoryRoot 'scripts\app-settings\apply.ps1') -Action plan
if (Confirm-Step 'Copy these app settings onto this machine?') {
    Invoke-Step 'app settings' { & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repositoryRoot 'scripts\app-settings\apply.ps1') -Action apply }
}

Write-Host "`n[Environment variables]"
if (Confirm-Step 'Apply config/env.json?') {
    Invoke-Step 'env apply' { & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repositoryRoot 'scripts\env\apply.ps1') -Action apply }
}

Write-Host "`n[Windows settings]"
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repositoryRoot 'scripts\windows\run.ps1') -Action plan
if (Confirm-Step 'Apply these Windows settings?') {
    Invoke-Step 'win apply' { & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repositoryRoot 'scripts\windows\run.ps1') -Action apply }
}

Write-Host ''
if ($failures.Count -gt 0) {
    Write-Host "Finished with failures:`n  $($failures -join "`n  ")" -ForegroundColor Red
    exit 1
}
Write-Host 'All done. Restart recommended.' -ForegroundColor Green
