# Installs what packages.config.json lists. A package is "name" (Chocolatey) or "source:name" for
# winget, npm, pip, composer and vscode. "winget:Id|Display name" also matches apps winget can't tie to an id.
param(
    [ValidateSet('list', 'plan', 'install', 'setup', 'scan')][string]$Action = 'plan',
    [string]$Only = '',
    [switch]$Yes,
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) 'packages.config.json')
)

. (Join-Path $PSScriptRoot '..\windows_config\lib\common.ps1')
$ErrorActionPreference = 'Continue'

$groups = (Read-JsonFile $ConfigPath).groups
$groupNames = @($groups.PSObject.Properties.Name)
$selectedNames = @($Only -split ',' | Where-Object { $_ })
foreach ($name in $selectedNames) {
    if ($groupNames -notcontains $name) { throw "Unknown group '$name'. Run: syscli packages list" }
}

function Update-SessionPath {
    $env:Path = @([Environment]::GetEnvironmentVariable('Path', 'Machine'), [Environment]::GetEnvironmentVariable('Path', 'User'), "$env:ProgramData\chocolatey\bin") -join ';'
}

function ConvertTo-PackageEntry([string]$Text) {
    $source = 'choco'
    $body = $Text
    if ($Text -match '^(winget|npm|pip|composer|vscode):(.+)$') { $source = $Matches[1]; $body = $Matches[2] }
    $parts = $body -split '\|', 2
    return [pscustomobject]@{ Source = $source; Name = $parts[0]; DisplayName = $(if ($parts.Count -gt 1) { $parts[1] } else { '' }); Text = $Text }
}

# Each manager is asked once, and only if a selected package uses it.
$installedCache = @{}
function Get-InstalledNames([string]$Source) {
    if ($installedCache.ContainsKey($Source)) { return $installedCache[$Source] }
    $command = @{ choco = 'choco'; winget = 'winget'; npm = 'npm'; pip = 'python'; composer = 'composer'; vscode = 'code' }[$Source]
    $names = @()
    if (Get-Command $command -ErrorAction SilentlyContinue) {
        switch ($Source) {
            'choco' { $names = @(choco list --limit-output | ForEach-Object { ($_ -split '\|')[0] }) }
            'winget' { $names = @(winget list --disable-interactivity --accept-source-agreements 2>$null) }
            'npm' {
                $tree = npm ls -g --depth=0 --json 2>$null | Out-String | ConvertFrom-Json
                if ($tree.dependencies) { $names = @($tree.dependencies.PSObject.Properties.Name) }
            }
            'pip' { $names = @(python -m pip list --format=freeze 2>$null | ForEach-Object { ($_ -split '==')[0] }) }
            'composer' { $names = @(composer global show --direct --name-only 2>$null | ForEach-Object { "$_".Trim() }) }
            'vscode' { $names = @(code --list-extensions 2>$null) }
        }
    }
    $installedCache[$Source] = $names
    return $names
}

function Test-PackageInstalled($Package) {
    $installed = Get-InstalledNames $Package.Source
    if ($Package.Source -ne 'winget') { return @($installed | Where-Object { $_ -ieq $Package.Name }).Count -gt 0 }
    $idPattern = "\s$([regex]::Escape($Package.Name))(\s|$)"
    if ($installed -match $idPattern) { return $true }
    return $Package.DisplayName -and ($installed -match "^$([regex]::Escape($Package.DisplayName))(\s|$)")
}

function Install-Package($Package) {
    switch ($Package.Source) {
        'choco' { choco install -y $Package.Name }
        'winget' { winget install --id $Package.Name --exact --silent --accept-package-agreements --accept-source-agreements }
        'npm' { npm install -g $Package.Name }
        'pip' { python -m pip install $Package.Name }
        'composer' { composer global require $Package.Name --no-interaction }
        'vscode' { code --install-extension $Package.Name --force }
    }
    if ($LASTEXITCODE -ne 0) { throw "exit code $LASTEXITCODE" }
}

if ($Action -eq 'list') {
    foreach ($name in $groupNames) {
        $state = if ($groups.$name.default) { 'on ' } else { 'off' }
        Write-Host "$state $name"
        Write-Host "    $($groups.$name.packages -join ', ')"
    }
    exit 0
}

if ($Action -eq 'scan') {
    $listed = @($groupNames | ForEach-Object { $groups.$_.packages } | ForEach-Object { (ConvertTo-PackageEntry $_).Name.ToLower() })
    $chocoHelpers = '\.(install|portable)$|\.extension$|^(chocolatey|kb\d+|vcredist|dotnet|visualstudio-installer|python3|python3\d+)'
    foreach ($source in 'choco', 'npm', 'pip', 'composer', 'vscode') {
        $unlisted = @(Get-InstalledNames $source | Where-Object { $listed -notcontains "$_".ToLower() -and "$_" -notmatch $chocoHelpers -and "$_" -notin 'npm', 'pip', 'setuptools', 'wheel' })
        Write-Host "$source not listed: $(if ($unlisted) { $unlisted -join ', ' } else { '(none)' })"
    }
    Write-Host 'winget and manual installs are not scanned: compare with winget list.'
    exit 0
}

if ($Action -eq 'setup' -and -not (Test-IsAdministrator)) { throw 'setup asks questions, so run it from an elevated terminal or through the installer. Otherwise use: syscli packages install' }
if ($Action -eq 'install' -and -not (Test-IsAdministrator)) {
    $argumentText = '-Action install'
    if ($Only) { $argumentText += " -Only '$Only'" }
    exit (Invoke-SelfElevated $PSCommandPath $argumentText)
}

$failures = New-Object System.Collections.ArrayList
$missingCount = 0
foreach ($name in $groupNames) {
    $group = $groups.$name
    if ($selectedNames.Count -gt 0) { if ($selectedNames -notcontains $name) { continue } }
    elseif ($Action -eq 'setup' -and -not $Yes) {
        $defaultText = if ($group.default) { 'y' } else { 'n' }
        $typed = Read-Host "Install $name ($($group.packages -join ', '))? (y/n) [$defaultText]"
        $wanted = if ($typed) { $typed -eq 'y' } else { [bool]$group.default }
        if (-not $wanted) { continue }
    }
    elseif (-not $group.default) { continue }

    Write-Host $name -ForegroundColor Cyan
    foreach ($packageText in $group.packages) {
        $package = ConvertTo-PackageEntry $packageText
        if (Test-PackageInstalled $package) { continue }
        $missingCount++
        if ($Action -eq 'plan') { Write-Host "  [would install] $packageText" -ForegroundColor Yellow; continue }
        Write-Host "  [installing] $packageText" -ForegroundColor Yellow
        try {
            Install-Package $package
            $installedCache.Remove($package.Source)
            Update-SessionPath
        }
        catch { [void]$failures.Add("$packageText ($($_.Exception.Message))") }
    }
}

Write-Host ''
$verb = if ($Action -eq 'plan') { 'missing' } else { 'processed' }
Write-Host "$missingCount packages $verb."
if ($failures.Count -gt 0) {
    Write-Host "Failed:`n  $($failures -join "`n  ")" -ForegroundColor Red
    exit 1
}
exit 0
