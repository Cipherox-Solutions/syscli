# Uninstalls OneDrive and blocks its sync. Off by default: check your files are not cloud-only first
param([string]$Action, $Settings)

Invoke-RegistryTweak $Action @(
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive'; Name = 'DisableFileSyncNGSC'; Value = 1 }
)
if ($Action -eq 'revert') {
    Write-Note 'OneDrive itself is not reinstalled: run winget install Microsoft.OneDrive if you want it back'
    return
}

$installer = @("$env:SystemRoot\System32\OneDriveSetup.exe", "$env:SystemRoot\SysWOW64\OneDriveSetup.exe") |
    Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
$isInstalled = (Test-Path -LiteralPath "$env:LOCALAPPDATA\Microsoft\OneDrive\OneDrive.exe") -or (Test-Path -LiteralPath "$env:ProgramFiles\Microsoft OneDrive\OneDrive.exe")
if (-not $isInstalled) { return }
Write-Change 'uninstall OneDrive'
if (Test-IsDryRun) { return }
if (-not $installer) { throw 'OneDriveSetup.exe not found: uninstall OneDrive from Settings > Apps' }
Stop-Process -Name OneDrive -Force -ErrorAction SilentlyContinue
Start-Process -FilePath $installer -ArgumentList '/uninstall' -Wait
