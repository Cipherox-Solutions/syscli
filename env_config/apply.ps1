# Applies env.config.json plus the git-ignored .local/env.json (secrets) to the Windows environment.
# PATH entries are only added; `syscli env unset` removes a variable, not a PATH entry.
param(
    [ValidateSet('plan', 'apply', 'remove')][string]$Action = 'plan',
    [string]$Name = '',
    [ValidateSet('user', 'machine')][string]$Scope = 'user'
)

. (Join-Path $PSScriptRoot '..\windows_config\lib\common.ps1')

$registryPathByScope = @{
    user    = 'HKCU:\Environment'
    machine = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment'
}

function Get-NormalizedPathEntry([string]$Entry) {
    return [Environment]::ExpandEnvironmentVariables($Entry).TrimEnd('\').ToLowerInvariant()
}

# Registry writes keep %VAR% references, which [Environment]::SetEnvironmentVariable expands away.
function Set-EnvironmentValue([string]$RegistryPath, [string]$VariableName, [string]$Value) {
    $kind = if ($Value.Contains('%')) { 'ExpandString' } else { 'String' }
    Set-RegistryValue $RegistryPath $VariableName $Value $kind
}

function Add-PathEntries([string]$RegistryPath, [string[]]$Entries) {
    $state = Get-RegistryValueState $RegistryPath 'Path'
    $currentEntries = @(if ($state) { "$($state.value)" -split ';' | Where-Object { $_ } })
    $knownEntries = @($currentEntries | ForEach-Object { Get-NormalizedPathEntry $_ })
    $missingEntries = @($Entries | Where-Object { $knownEntries -notcontains (Get-NormalizedPathEntry $_) })
    foreach ($entry in $missingEntries) { Write-Change "PATH add $entry" }
    if ($missingEntries.Count -gt 0 -and -not (Test-IsDryRun)) {
        Set-RegistryValue $RegistryPath 'Path' (($currentEntries + $missingEntries) -join ';') 'ExpandString'
    }
}

function Set-EnvironmentSection([string]$RegistryPath, $Section) {
    if ($Section.vars) {
        foreach ($property in $Section.vars.PSObject.Properties) {
            $value = "$($property.Value)"
            if ($value -match '^([A-Za-z]):\\' -and -not (Test-Path -LiteralPath "$($Matches[1]):\")) {
                throw "$($property.Name) points at drive $($Matches[1]): which does not exist on this machine. Override it in .local\env.json."
            }
            $state = Get-RegistryValueState $RegistryPath $property.Name
            if ($state -and "$($state.value)" -ceq $value) { continue }
            # Names only: values may be secrets and this output reaches logs.
            Write-Change "set $($property.Name)"
            if (-not (Test-IsDryRun)) { Set-EnvironmentValue $RegistryPath $property.Name $value }
        }
    }
    if ($Section.path) { Add-PathEntries $RegistryPath @($Section.path) }
}

function Send-EnvironmentChangedBroadcast {
    if (-not ('CxSyscli.NativeMethods' -as [type])) {
        Add-Type -Namespace CxSyscli -Name NativeMethods -MemberDefinition '[DllImport("user32.dll", CharSet = CharSet.Auto)] public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, UIntPtr wParam, string lParam, uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);'
    }
    $result = [UIntPtr]::Zero
    [void][CxSyscli.NativeMethods]::SendMessageTimeout([IntPtr]0xffff, 0x1A, [UIntPtr]::Zero, 'Environment', 2, 5000, [ref]$result)
}

if ($Action -eq 'remove') {
    if (-not $Name) { throw 'remove needs -Name' }
    if ($Scope -eq 'machine' -and -not (Test-IsAdministrator)) {
        exit (Invoke-SelfElevated $PSCommandPath "-Action remove -Scope machine -Name '$Name'")
    }
    $registryPath = $registryPathByScope[$Scope]
    if (Get-RegistryValueState $registryPath $Name) {
        Remove-ItemProperty -LiteralPath $registryPath -Name $Name
        Write-Change "removed $Name"
        Send-EnvironmentChangedBroadcast
    }
    exit 0
}

$repositoryRoot = Split-Path $PSScriptRoot -Parent
$configs = @(Read-JsonFile (Join-Path (Split-Path $PSScriptRoot -Parent) 'env.config.json'))
$localConfigPath = Join-Path $repositoryRoot '.local\env.json'
if (Test-Path -LiteralPath $localConfigPath) { $configs += Read-JsonFile $localConfigPath }

$machineSectionsHaveContent = $false
foreach ($config in $configs) {
    if ($config.machine -and ($config.machine.path -or @($config.machine.vars.PSObject.Properties).Count -gt 0)) {
        $machineSectionsHaveContent = $true
    }
}
if ($Action -eq 'apply' -and $machineSectionsHaveContent -and -not (Test-IsAdministrator)) {
    exit (Invoke-SelfElevated $PSCommandPath '-Action apply')
}

$CxRunState.IsDryRun = ($Action -eq 'plan')
foreach ($config in $configs) {
    if ($config.user) { Set-EnvironmentSection $registryPathByScope.user $config.user }
    if ($config.machine) { Set-EnvironmentSection $registryPathByScope.machine $config.machine }
}
if (-not $CxRunState.IsDryRun -and $CxRunState.PendingChangeCount -gt 0) { Send-EnvironmentChangedBroadcast }
$verb = if ($CxRunState.IsDryRun) { 'pending' } else { 'made' }
Write-Host "$($CxRunState.PendingChangeCount) changes $verb. Open a new terminal to see them."
