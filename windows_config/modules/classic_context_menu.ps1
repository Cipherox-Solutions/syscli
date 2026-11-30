# Restores the full right-click menu without Show more options
param([string]$Action, $Settings)

Invoke-RegistryTweak $Action @(
    @{ Path = 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32'; Name = '(default)'; Value = ''; Kind = 'String' }
)
Request-SignOut
