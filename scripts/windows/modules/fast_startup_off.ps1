# Turns off Fast Startup so a shutdown is a real shutdown
param([string]$Action, $Settings)

Invoke-RegistryTweak $Action @(
    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power'; Name = 'HiberbootEnabled'; Value = 0 }
)
Request-Reboot
