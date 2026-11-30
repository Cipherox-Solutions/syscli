# Print Screen no longer opens Snipping Tool, so Lightshot can own the key
param([string]$Action, $Settings)

Invoke-RegistryTweak $Action @(
    @{ Path = 'HKCU:\Control Panel\Keyboard'; Name = 'PrintScreenKeyForSnippingEnabled'; Value = 0 }
)
Request-SignOut
