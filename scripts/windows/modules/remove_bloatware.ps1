# Uninstalls the Store apps listed in config, for all users and future accounts
param([string]$Action, $Settings)

if ($Action -eq 'revert') {
    Write-Note 'removed apps do not come back automatically: reinstall the ones you want from the Store'
    return
}

# dism.exe, not Get-AppxProvisionedPackage: the cmdlet is denied on some machines even when elevated.
function Get-ProvisionedPackages {
    $packages = @()
    $packageName = ''
    $dismOutput = dism.exe /online /get-provisionedappxpackages /english
    # Provisioning only affects accounts created later, so a denial here must not block removal for existing users.
    if ($LASTEXITCODE -ne 0) {
        Write-Note "dism cannot read provisioned apps (exit code $LASTEXITCODE, see C:\Windows\Logs\DISM\dism.log): new user accounts may still get these apps"
        return @()
    }
    foreach ($line in $dismOutput) {
        if ($line -match '^PackageName\s*:\s*(.+)$') { $packageName = $Matches[1].Trim() }
        elseif ($line -match '^DisplayName\s*:\s*(.+)$') { $packages += [pscustomobject]@{ DisplayName = $Matches[1].Trim(); PackageName = $packageName } }
    }
    return $packages
}

$isAdministrator = Test-IsAdministrator
$installedPackages = if ($isAdministrator) { Get-AppxPackage -AllUsers } else { Get-AppxPackage }
$provisionedPackages = if ($isAdministrator) { @(Get-ProvisionedPackages) } else { @() }

$failedPackages = @()
foreach ($packageName in $Settings.packages) {
    $installed = @($installedPackages | Where-Object { $_.Name -eq $packageName })
    $provisioned = @($provisionedPackages | Where-Object { $_.DisplayName -eq $packageName })
    if ($installed.Count -eq 0 -and $provisioned.Count -eq 0) { continue }
    Write-Change "remove $packageName"
    if (Test-IsDryRun) { continue }
    try {
        foreach ($package in $installed) { Remove-AppxPackage -Package $package.PackageFullName -AllUsers }
        foreach ($package in $provisioned) {
            dism.exe /online /remove-provisionedappxpackage /packagename:$($package.PackageName) | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "dism exit code $LASTEXITCODE" }
        }
    }
    catch {
        $failedPackages += "$packageName ($($_.Exception.Message.Trim() -replace '\s+', ' '))"
    }
}
if ($failedPackages.Count -gt 0) { throw "Could not remove: $($failedPackages -join '; ')" }
