# Docker Desktop settings and engine options from config, including Docker AI off
param([string]$Action, $Settings)

$files = @(
    @{ Path = "$env:APPDATA\Docker\settings-store.json"; Desired = $Settings.desktop; Label = 'docker_desktop' }
    @{ Path = "$env:USERPROFILE\.docker\daemon.json"; Desired = $Settings.daemon; Label = 'docker_daemon' }
)

foreach ($file in $files) {
    $backupPath = Join-Path (Get-StateDirectory) "$($file.Label).original.json"

    if ($Action -eq 'revert') {
        if (-not (Test-Path -LiteralPath $backupPath)) { continue }
        Write-Change "$($file.Path): restore the original"
        if (-not (Test-IsDryRun)) { Move-Item -LiteralPath $backupPath -Destination $file.Path -Force }
        continue
    }

    if (-not (Test-Path -LiteralPath $file.Path)) { Write-Note "$($file.Path) not found, is Docker Desktop installed?"; continue }
    $current = Read-JsonFile $file.Path
    $isChanged = $false
    foreach ($property in $file.Desired.PSObject.Properties) {
        $currentJson = ConvertTo-Json -InputObject $current.($property.Name) -Depth 10 -Compress
        $desiredJson = ConvertTo-Json -InputObject $property.Value -Depth 10 -Compress
        if ($currentJson -ceq $desiredJson) { continue }
        Write-Change "$($file.Label) $($property.Name): $currentJson -> $desiredJson"
        $current | Add-Member -NotePropertyName $property.Name -NotePropertyValue $property.Value -Force
        $isChanged = $true
    }
    if (-not $isChanged -or (Test-IsDryRun)) { continue }
    if (-not (Test-Path -LiteralPath $backupPath)) { Copy-Item -LiteralPath $file.Path -Destination $backupPath }
    # UTF-8 without a BOM: Docker's parser rejects one.
    [IO.File]::WriteAllText($file.Path, (ConvertTo-Json -InputObject $current -Depth 10))
    Write-Note 'restart Docker Desktop to use it'
}
