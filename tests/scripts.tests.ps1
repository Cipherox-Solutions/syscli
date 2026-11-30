# Exercises the backup/apply/revert logic against a scratch HKCU key. Touches no real Windows setting.
$repositoryRoot = Split-Path $PSScriptRoot -Parent
$env:CX_SYSCLI_STATE_DIR = Join-Path $env:TEMP "cx_syscli_test_$PID"
. (Join-Path $repositoryRoot 'scripts\lib\common.ps1')

$scratchKey = "HKCU:\Software\cx_syscli_test_$PID"
$script:FailureCount = 0

function Assert-Equal($Expected, $Actual, [string]$Label) {
    if ("$Expected" -ceq "$Actual") { Write-Host "ok   $Label"; return }
    $script:FailureCount++
    Write-Host "FAIL $Label`: expected '$Expected', got '$Actual'" -ForegroundColor Red
}

function Get-ScratchValue([string]$Name) {
    $state = Get-RegistryValueState $scratchKey $Name
    if ($state) { return Format-RegistryValue $state.value }
    return '(absent)'
}

try {
    New-Item -Path $scratchKey -Force | Out-Null
    New-ItemProperty -LiteralPath $scratchKey -Name 'existing' -Value 7 -PropertyType DWord | Out-Null
    $entries = @(
        @{ Path = $scratchKey; Name = 'existing'; Value = 1 }
        @{ Path = $scratchKey; Name = 'created'; Value = 'x'; Kind = 'String' }
        @{ Path = $scratchKey; Name = 'blob'; Value = [byte[]](0x90, 0x12); Kind = 'Binary' }
        @{ Path = "$scratchKey\sub"; Name = '(default)'; Value = ''; Kind = 'String' }
    )

    $CxRunState.IsDryRun = $true
    Invoke-RegistryTweak 'apply' $entries
    Assert-Equal 7 (Get-ScratchValue 'existing') 'plan changes nothing'
    Assert-Equal 4 $CxRunState.PendingChangeCount 'plan counts every change'

    # Modules run as child scripts, so dry-run must hold across that boundary.
    $childModulePath = Join-Path (Get-StateDirectory) 'child_module.ps1'
    Set-Content -LiteralPath $childModulePath -Value 'param($Entries) Invoke-RegistryTweak ''apply'' $Entries'
    & $childModulePath -Entries $entries
    Assert-Equal 7 (Get-ScratchValue 'existing') 'plan changes nothing from a child module'

    $CxRunState.IsDryRun = $false
    Invoke-RegistryTweak 'apply' $entries
    Assert-Equal 1 (Get-ScratchValue 'existing') 'apply sets an existing value'
    Assert-Equal 'x' (Get-ScratchValue 'created') 'apply creates a missing value'
    Assert-Equal '144,18' (Get-ScratchValue 'blob') 'apply writes binary'
    Assert-Equal '' ((Get-Item "$scratchKey\sub").GetValue('')) 'apply writes an empty default value'

    $CxRunState.PendingChangeCount = 0
    Invoke-RegistryTweak 'apply' $entries
    Assert-Equal 0 $CxRunState.PendingChangeCount 'second apply is a no-op'

    Set-RegistryValue $scratchKey 'existing' 2 'DWord'
    Invoke-RegistryTweak 'apply' $entries
    $CxRunState.BackupEntries = $null
    Invoke-RegistryTweak 'revert' $entries
    Assert-Equal 7 (Get-ScratchValue 'existing') 'revert restores the original, read back from disk'
    Assert-Equal '(absent)' (Get-ScratchValue 'created') 'revert removes what apply created'
    Assert-Equal 0 (Get-BackupEntries).Count 'revert empties the backup'
    Assert-Equal $false (Test-Path -LiteralPath "$scratchKey\sub") 'revert removes a key left empty'

    # Domains: hosts lines outside the managed block must survive, and re-applying must not grow the file.
    $scratchDirectory = Get-StateDirectory
    $hostsPath = Join-Path $scratchDirectory 'hosts'
    $domainsPath = Join-Path $scratchDirectory 'domains.json'
    $generatedDirectory = Join-Path $scratchDirectory 'generated'
    Set-Content -LiteralPath $hostsPath -Value @('# a comment', '127.0.0.1 other.local')
    Set-Content -LiteralPath $domainsPath -Value '{"domains":{"aa.local":3343,"bb.local":1111}}'
    $domainsScript = Join-Path $repositoryRoot 'scripts\domains\apply.ps1'
    foreach ($round in 1, 2) {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $domainsScript -Action write_hosts -ConfigPath $domainsPath -HostsPath $hostsPath
    }
    $hostsLines = @(Get-Content -LiteralPath $hostsPath)
    Assert-Equal 6 $hostsLines.Count 'hosts block is written once'
    Assert-Equal '127.0.0.1 other.local' $hostsLines[1] 'other hosts lines survive'
    Assert-Equal '127.0.0.1 bb.local' $hostsLines[4] 'hosts block lists the domains'

    Set-Content -LiteralPath $domainsPath -Value '{"domains":{"other.local":3000}}'
    & powershell -NoProfile -ExecutionPolicy Bypass -File $domainsScript -Action write_hosts -ConfigPath $domainsPath -HostsPath $hostsPath
    Assert-Equal 2 @(Get-Content -LiteralPath $hostsPath).Count 'a name already on 127.0.0.1 gets no second entry'

    Add-Content -LiteralPath $hostsPath -Value '192.0.2.5 elsewhere.local'
    Set-Content -LiteralPath $domainsPath -Value '{"domains":{"elsewhere.local":3000}}'
    $ErrorActionPreference = 'Continue'
    & powershell -NoProfile -ExecutionPolicy Bypass -File $domainsScript -Action plan -ConfigPath $domainsPath -HostsPath $hostsPath 2>&1 | Out-Null
    $refusedExitCode = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    Assert-Equal 1 $refusedExitCode 'a name pointing elsewhere is refused'

    Set-Content -LiteralPath $domainsPath -Value '{"domains":{"aa.local":3343}}'
    $hostsBeforeApply = (Get-Content -LiteralPath $hostsPath) -join "`n"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $domainsScript -Action write_hosts -ConfigPath $domainsPath -HostsPath $hostsPath
    Assert-Equal $false ((Get-Content -LiteralPath $hostsPath) -join "`n" -ceq $hostsBeforeApply) 'removing a domain updates the block'
    & powershell -NoProfile -ExecutionPolicy Bypass -File $domainsScript -Action plan -ConfigPath $domainsPath -HostsPath $hostsPath -GeneratedDirectory $generatedDirectory | Out-Null
    Assert-Equal 0 $LASTEXITCODE 'domains plan runs'

    # Domain targets: a port goes to the host, container:port goes to the container, anything else is refused.
    Set-Content -LiteralPath $domainsPath -Value '{"domains":{"port.local":4453,"box.local":"my_box:80"}}'
    $targetsOutput = & powershell -NoProfile -ExecutionPolicy Bypass -File $domainsScript -Action plan -ConfigPath $domainsPath -HostsPath $hostsPath
    Assert-Equal 'http://port.local -> host.docker.internal:4453' $targetsOutput[0] 'a port targets the host'
    Assert-Equal 'http://box.local -> my_box:80' $targetsOutput[1] 'container:port targets the container'
    Set-Content -LiteralPath $domainsPath -Value '{"domains":{"bad.local":"no port"}}'
    $ErrorActionPreference = 'Continue'
    & powershell -NoProfile -ExecutionPolicy Bypass -File $domainsScript -Action plan -ConfigPath $domainsPath -HostsPath $hostsPath 2>&1 | Out-Null
    $badTargetExitCode = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    Assert-Equal 1 $badTargetExitCode 'a bad target is refused'

    # Tools: a repo clones once, a required tool comes along, and a folder holding another repo is refused.
    $originRepository = Join-Path $scratchDirectory 'origin_repo'
    New-Item -ItemType Directory -Path $originRepository | Out-Null
    $ErrorActionPreference = 'Continue'
    git -C $originRepository init -q 2>&1 | Out-Null
    git -C $originRepository -c user.name=t -c user.email=t@t commit -q --allow-empty -m first 2>&1 | Out-Null
    $toolsConfigPath = Join-Path $scratchDirectory 'tools.json'
    $toolsAnswersPath = Join-Path $scratchDirectory 'answers\tools.json'
    $toolsWorkspace = Join-Path $scratchDirectory 'workspace'
    ConvertTo-Json -Depth 5 -InputObject @{
        workspace = $toolsWorkspace
        tools = [ordered]@{
            base = @{ question = 'base?'; default = $false; repo = $originRepository; directory = 'base_dir' }
            child = @{ question = 'child?'; default = $true; requires = @('base') }
        }
    } | Set-Content -LiteralPath $toolsConfigPath
    $toolsScript = Join-Path $repositoryRoot 'scripts\tools\run.ps1'
    $toolsArguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $toolsScript, '-Action', 'setup', '-Yes', '-ConfigPath', $toolsConfigPath, '-AnswersPath', $toolsAnswersPath)
    & powershell @toolsArguments 2>&1 | Out-Null
    Assert-Equal 0 $LASTEXITCODE 'tools setup succeeds'
    Assert-Equal $true (Test-Path -LiteralPath (Join-Path $toolsWorkspace 'base_dir\.git')) 'a required tool is cloned'
    $secondToolsRun = & powershell @toolsArguments 2>&1
    Assert-Equal '0 changes made.' (@($secondToolsRun | Where-Object { "$_" -match 'changes made' })[0]) 'a second tools setup clones nothing'
    git -C (Join-Path $toolsWorkspace 'base_dir') remote set-url origin https://example.invalid/other.git 2>&1 | Out-Null
    & powershell @toolsArguments 2>&1 | Out-Null
    Assert-Equal 1 $LASTEXITCODE 'a folder holding another repo is refused'
    $ErrorActionPreference = 'Stop'

    # App settings: capture stores a file, apply restores it, and a file holding a secret is refused.
    $settingsMachineFile = Join-Path $scratchDirectory 'machine_settings.json'
    $settingsStore = Join-Path $scratchDirectory 'settings_store'
    $settingsConfigPath = Join-Path $scratchDirectory 'app_settings.json'
    Set-Content -LiteralPath $settingsMachineFile -Value '{"theme":"dark"}'
    ConvertTo-Json -Depth 4 -InputObject @{ files = @{ 'a.json' = @{ enabled = $true; path = $settingsMachineFile } } } | Set-Content -LiteralPath $settingsConfigPath
    $settingsScript = Join-Path $repositoryRoot 'scripts\app-settings\apply.ps1'
    $settingsArguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $settingsScript, '-ConfigPath', $settingsConfigPath, '-StoreDirectory', $settingsStore, '-Action')
    & powershell @settingsArguments capture | Out-Null
    Assert-Equal $true (Test-Path -LiteralPath (Join-Path $settingsStore 'a.json')) 'capture stores the file'
    Set-Content -LiteralPath $settingsMachineFile -Value '{"theme":"light"}'
    & powershell @settingsArguments plan | Out-Null
    Assert-Equal '{"theme":"light"}' ((Get-Content -LiteralPath $settingsMachineFile) -join '') 'settings plan changes nothing'
    & powershell @settingsArguments apply | Out-Null
    Assert-Equal '{"theme":"dark"}' ((Get-Content -LiteralPath $settingsMachineFile) -join '') 'apply restores the stored file'
    Set-Content -LiteralPath $settingsMachineFile -Value '{"api_key":"abcdefgh12345678"}'
    & powershell @settingsArguments capture | Out-Null
    Assert-Equal 1 $LASTEXITCODE 'a file with a secret is refused'
    Assert-Equal '{"theme":"dark"}' ((Get-Content -LiteralPath (Join-Path $settingsStore 'a.json')) -join '') 'a refused secret never reaches the store'

    # Packages: the real config parses, and every group lists packages.
    $packagesOutput = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repositoryRoot 'scripts\packages\apply.ps1') -Action list
    Assert-Equal 0 $LASTEXITCODE 'packages list runs'
    Assert-Equal $true (@($packagesOutput | Where-Object { "$_" -match 'npm:cf' }).Count -gt 0) 'packages list shows the Cloudflare CLI'

    # Startup: disabling flips StartupApproved and keeps the Run entry; enabling flips it back.
    $startupRoot = "$scratchKey\startup"
    New-Item -Path "$startupRoot\Run" -Force | Out-Null
    New-ItemProperty -LiteralPath "$startupRoot\Run" -Name 'someapp' -Value 'x.exe' -PropertyType String | Out-Null
    $startupScript = Join-Path $repositoryRoot 'scripts\system\startup.ps1'
    & powershell -NoProfile -ExecutionPolicy Bypass -File $startupScript -Action disable -Name someapp -RegistryRoot $startupRoot | Out-Null
    Assert-Equal 3 (Get-RegistryValueState "$startupRoot\Explorer\StartupApproved\Run" 'someapp').value[0] 'startup disable marks the entry off'
    Assert-Equal 'x.exe' (Get-RegistryValueState "$startupRoot\Run" 'someapp').value 'startup disable keeps the entry'
    & powershell -NoProfile -ExecutionPolicy Bypass -File $startupScript -Action enable -Name someapp -RegistryRoot $startupRoot | Out-Null
    Assert-Equal 2 (Get-RegistryValueState "$startupRoot\Explorer\StartupApproved\Run" 'someapp').value[0] 'startup enable marks the entry on'

    # Links: an existing folder moves to the target, its content survives, and a second run does nothing.
    $linkFrom = Join-Path $scratchDirectory 'link_from'
    $linkTo = Join-Path $scratchDirectory 'link_to'
    New-Item -ItemType Directory -Path $linkFrom | Out-Null
    Set-Content -LiteralPath (Join-Path $linkFrom 'kept.txt') -Value 'kept'
    $linksPath = Join-Path $scratchDirectory 'links.json'
    ConvertTo-Json -Depth 4 -InputObject @{ links = @(@{ enabled = $true; from = $linkFrom; to = $linkTo }) } | Set-Content -LiteralPath $linksPath
    $linksScript = Join-Path $repositoryRoot 'scripts\links\apply.ps1'
    & powershell -NoProfile -ExecutionPolicy Bypass -File $linksScript -Action plan -ConfigPath $linksPath | Out-Null
    Assert-Equal $false (Test-Path -LiteralPath $linkTo) 'links plan moves nothing'
    & powershell -NoProfile -ExecutionPolicy Bypass -File $linksScript -Action apply -ConfigPath $linksPath | Out-Null
    Assert-Equal 'Junction' (Get-Item -LiteralPath $linkFrom).LinkType 'links apply creates the junction'
    Assert-Equal 'kept' (Get-Content -LiteralPath (Join-Path $linkFrom 'kept.txt')) 'content is reachable through the junction'
    $secondRun = & powershell -NoProfile -ExecutionPolicy Bypass -File $linksScript -Action apply -ConfigPath $linksPath
    Assert-Equal '0 changes made.' ($secondRun | Select-Object -Last 1) 'second links apply is a no-op'
    (Get-Item -LiteralPath $linkFrom).Delete()

    $config = Read-JsonFile (Join-Path $repositoryRoot 'config/windows.json')
    foreach ($name in $config.modules.PSObject.Properties.Name) {
        $errors = $null
        [void][Management.Automation.Language.Parser]::ParseFile((Join-Path $repositoryRoot "scripts\windows\modules\$name.ps1"), [ref]$null, [ref]$errors)
        Assert-Equal 0 $errors.Count "module $name parses"
    }
}
finally {
    Remove-Item -LiteralPath $scratchKey -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $env:CX_SYSCLI_STATE_DIR -Recurse -Force -ErrorAction SilentlyContinue
}

if ($script:FailureCount -gt 0) { Write-Host "$($script:FailureCount) failed" -ForegroundColor Red; exit 1 }
Write-Host 'all passed'
