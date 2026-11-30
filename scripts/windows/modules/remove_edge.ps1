# Uninstalls Microsoft Edge and blocks its reinstall; keeps WebView2, which other apps need to run
param([string]$Action, $Settings)

# {56EB18F8...} is Edge Stable in EdgeUpdate. WebView2 has its own id and is deliberately not blocked.
Invoke-RegistryTweak $Action @(
    @{ Path = 'HKLM:\SOFTWARE\Microsoft\EdgeUpdate'; Name = 'DoNotUpdateToEdgeWithChromium'; Value = 1 }
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\EdgeUpdate'; Name = 'Install{56EB18F8-B008-4CBD-B6D2-8C97FE7E9062}'; Value = 0 }
)
if ($Action -eq 'revert') {
    Write-Note 'Edge itself is not reinstalled: run winget install Microsoft.Edge if you want it back'
    return
}

$edgeDirectory = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application"
$shortcutPaths = @(
    "$env:PUBLIC\Desktop\Microsoft Edge.lnk"
    "$env:USERPROFILE\Desktop\Microsoft Edge.lnk"
    "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\Microsoft Edge.lnk"
)
$isInstalled = Test-Path -LiteralPath "$edgeDirectory\msedge.exe"

if ($isInstalled) {
    Write-Change 'uninstall Microsoft Edge'
    if (-not (Test-IsDryRun)) {
        Get-Process msedge -ErrorAction SilentlyContinue | Stop-Process -Force
        $installer = Get-ChildItem -Path "$edgeDirectory\*\Installer\setup.exe" | Select-Object -First 1
        if (-not $installer) { throw "Edge setup.exe not found under $edgeDirectory" }

        # Edge's setup refuses outside the EEA unless this legacy stub path exists.
        $legacyStubDirectory = "$env:SystemRoot\SystemApps\Microsoft.MicrosoftEdge_8wekyb3d8bbwe"
        if (-not (Test-Path -LiteralPath $legacyStubDirectory)) { New-Item -ItemType Directory -Path $legacyStubDirectory | Out-Null }
        $legacyStubFile = Join-Path $legacyStubDirectory 'MicrosoftEdge.exe'
        if (-not (Test-Path -LiteralPath $legacyStubFile)) { New-Item -ItemType File -Path $legacyStubFile | Out-Null }

        Start-Process -FilePath $installer.FullName -ArgumentList '--uninstall --system-level --force-uninstall' -Wait
        Remove-Item -LiteralPath $legacyStubFile
        if (Test-Path -LiteralPath "$edgeDirectory\msedge.exe") { throw 'Edge setup ran but msedge.exe is still there' }
    }
}

if ($isInstalled -or -not (Test-IsDryRun)) {
    foreach ($shortcutPath in $shortcutPaths) {
        if (-not (Test-Path -LiteralPath $shortcutPath)) { continue }
        Write-Change "remove $shortcutPath"
        if (-not (Test-IsDryRun)) { Remove-Item -LiteralPath $shortcutPath }
    }
}
