# Opens folders in a lightweight file manager; explorer.exe stays as the taskbar and desktop
param([string]$Action, $Settings)

if ($Action -eq 'apply' -and -not (Test-IsDryRun)) {
    $packageRoot = Join-Path $env:ChocolateyInstall "lib\$($Settings.choco_package)"
    if (-not (Test-Path -LiteralPath $packageRoot)) {
        choco install -y $Settings.choco_package
        if ($LASTEXITCODE -ne 0) { throw "choco install $($Settings.choco_package) failed with exit code $LASTEXITCODE" }
    }
    $executable = Get-ChildItem -LiteralPath $packageRoot -Recurse -Filter $Settings.executable_name | Select-Object -First 1
    if (-not $executable) { throw "$($Settings.executable_name) not found under $packageRoot" }
    $command = "`"$($executable.FullName)`" `"%1`""
}
else { $command = "<$($Settings.executable_name)> `"%1`"" }

# Directory and Drive only: Folder would also catch Control Panel and Recycle Bin, which only explorer.exe can open.
$entries = @()
foreach ($class in 'Directory', 'Drive') {
    $entries += @{ Path = "HKCU:\Software\Classes\$class\shell"; Name = '(default)'; Value = 'open_in_alternative_file_manager'; Kind = 'String' }
    $entries += @{ Path = "HKCU:\Software\Classes\$class\shell\open_in_alternative_file_manager\command"; Name = '(default)'; Value = $command; Kind = 'String' }
}
Invoke-RegistryTweak $Action $entries
