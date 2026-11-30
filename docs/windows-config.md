# Windows settings

Each Windows feature is one file in `windows_config/modules/`, switched on or off in `windows.config.json`.

Every module is described in [windows-modules.md](windows-modules.md).

## windows.config.json

```json
{
  "restore_point": true,
  "modules": {
    "web_search_off": { "enabled": true },
    "page_file": {
      "enabled": true,
      "files": [{ "drive": "E", "initial_mb": 24576, "max_mb": 32768 }]
    }
  }
}
```

- `restore_point`: asks Windows for a restore point before `apply`. If that fails, the run stops. Windows keeps at most one per 24 hours.
- `modules`: run order is the order in this file. Each module's extra fields are its settings.

Every entry must have a module file and every module file must have an entry; otherwise the run stops with an error.

## What apply does

`windows.config.json` is the truth:

| Module state | What `syscli win apply` does |
|---|---|
| enabled | applies it |
| disabled, was applied before | reverts it |
| disabled, never applied | nothing |

With `only=a,b`, the named modules are **applied even if they are off in config**, and the rest are not touched.

## Backup and revert

Before a registry value, service, task or startup entry changes, its original goes to `%LOCALAPPDATA%\cx_syscli\windows_backup.json`. Only the first original is kept, so revert returns to how the machine was before cx_syscli, however many times you applied.

Values that were already right get no backup, and revert leaves them alone.

These do not come back on revert:

- Store apps removed by `remove_bloatware`
- Edge and OneDrive
- BitLocker on a decrypted drive

The output says how to get each one back.

## Per-machine overrides

Create `.local/windows_config.json`, which is git-ignored. Each entry **replaces that whole module's entry** in `windows.config.json`:

```json
{
  "modules": {
    "page_file": {
      "enabled": true,
      "files": [{ "drive": "C", "initial_mb": 16384, "max_mb": 16384 }]
    }
  }
}
```

`syscli win enable` and `disable` edit the shared `windows.config.json`, not this file, and an override wins over them.

## Taking effect

The end of the output tells you what's needed:

- **Sign out and back in:** desktop, taskbar and Start menu changes
- **Reboot required:** page file, Fast Startup, long paths, Developer Mode
- `wsl --shutdown`: `.wslconfig` changes
- Restart Docker Desktop: Docker settings

## Adding a module

1. Create `windows_config/modules/<name>.ps1`.
2. Add `"<name>": { "enabled": true }` to `windows.config.json`.
3. Check it: `syscli win plan only=<name>`

For a registry-only feature, the whole file looks like this:

```powershell
# One line saying what it does; syscli win list shows this
param([string]$Action, $Settings)

Invoke-RegistryTweak $Action @(
    @{ Path = 'HKCU:\Software\Example'; Name = 'Setting'; Value = 0 }
)
Request-SignOut
```

`$Action` is `apply` or `revert`. Helpers from `lib/common.ps1`:

| Helper | Use |
|---|---|
| `Invoke-RegistryTweak` | registry values; `Kind` defaults to `DWord` |
| `Invoke-ServiceTweak` | disables services |
| `Invoke-ScheduledTaskTweak` | disables tasks |
| `Write-Change` | reports a change and counts it |
| `Write-Note` | reports something without counting it |
| `Test-IsDryRun` | true during a plan: **any custom change must check this** |
| `Test-IsAdministrator` | true when elevated |
| `Request-Reboot`, `Request-SignOut` | adds the message at the end |
| `Add-BackupEntry`, `Remove-BackupEntry`, `Get-BackupEntries` | your own backups |

The helpers honour dry-run for you. Custom code must call `Test-IsDryRun` before changing anything.
