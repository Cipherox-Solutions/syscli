# syscli

Rebuilds a Windows dev machine from config, and manages it afterwards from one CLI.

**Full documentation: [docs/README.md](docs/README.md)**

## New machine

1. Clone the repo.
2. Run `win_installer\setup.bat`. It asks for administrator rights, sets up `syscli` first (PHP, Composer, its dependencies and PATH), installs packages, then offers each config step. `setup.bat -Yes` takes every default.

Re-running is safe: whatever is already in place is skipped.

## Commands

| Command | What it does |
|---|---|
| `syscli win list` | Windows modules and their on/off state |
| `syscli win plan [only=a,b]` | what would change; changes nothing |
| `syscli win apply [only=a,b]` | apply `windows.config.json` |
| `syscli win revert [only=a,b]` | restore the values from before cx_syscli |
| `syscli win enable <module>` / `disable <module>` | flip a module in config, then apply or revert it |
| `syscli env list\|plan\|apply` | environment variables from `env.config.json` |
| `syscli env set NAME=VALUE [scope=machine] [secret=y]` | save and apply; secrets go to `.local/env.json` |
| `syscli env unset NAME [scope=machine]` | remove from config and Windows |
| `syscli domains list\|plan\|apply` | local domains from `domains.config.json` |
| `syscli domains containers` | running containers, ports and networks |
| `syscli domains add <domain> <port>` | domain to a published port, save and apply |
| `syscli domains add <domain> <container:port>` | domain to a container on `devnet`, save and apply |
| `syscli domains remove <domain>` | save and apply |
| `syscli tools list` | tools in `tools.config.json` and your answers |
| `syscli tools setup` | asks for the directory and each tool, then clones and sets them up |
| `syscli tools install [only=a,b]` | set up with saved answers, or only the named tools |
| `syscli packages list\|plan\|scan\|install` | apps and CLI tools from `packages.config.json` |
| `syscli appsettings list\|plan\|capture\|apply` | app settings kept in git, from `app_settings.config.json` |
| `syscli links plan\|apply` | move folders off C: with junctions from `links.config.json` |
| `syscli doctor` | health report: memory, page file, disks, Docker, crashes |
| `syscli docker reclaim` | give the Docker VM's page cache back to Windows |
| `syscli startup list` | programs that start at login |
| `syscli startup disable <name>` / `enable <name>` | switch one off or on, without deleting it |

## Layout

Every config file is in the repo root, named `*.config.json`: `windows`, `env`, `domains`, `tools`, `links`, `packages`, `app_settings`.

- `windows.config.json`: every Windows feature, on or off, with its settings. `windows.config.json` is the truth: `win apply` applies enabled modules and reverts disabled ones that were applied.
- `windows_config/modules/<name>.ps1`: one file per feature, first line says what it does.
- `windows_config/run.ps1`: the engine. `lib/common.ps1`: registry, service and task helpers with backup.
- `.local/` (git-ignored): secrets and per-machine overrides. `.local/windows_config.json` replaces whole module entries, for example when a machine has other drives for `page_file`.
- Backups of original values: `%LOCALAPPDATA%\cx_syscli`.

## Adding a Windows feature

1. Add `windows_config/modules/<name>.ps1`. Its first line is the description; it takes `-Action` and `-Settings`.
2. Add `"<name>": { "enabled": true }` to `windows.config.json`.
3. Check with `syscli win plan only=<name>`.

## Adding a tool

1. Add an entry to `tools.config.json`: `question`, `default`, and optionally `repo`, `branch`, `directory`, `requires`.
2. If it needs more than a clone, add `tools_config/tools/<name>.ps1`; it takes `-Settings`, `-Workspace` and `-Directory`, and must be safe to re-run.

## Tests

```bash
composer check
powershell -NoProfile -ExecutionPolicy Bypass -File tests/windows_config.tests.ps1
```

`composer check` runs PHPStan and the PHP tests of the commands. The PowerShell tests use a scratch registry key and scratch files, never real settings.

## License

Apache-2.0

---

[Our open-source projects](https://cipherox.com/open-source/) · [Support our open-source work](https://cipherox.com/support/) · Made by [Cipherox](https://cipherox.com/)
