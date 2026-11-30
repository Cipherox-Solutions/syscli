# syscli

Rebuilds a Windows dev machine from config, and manages it afterwards from one CLI.

A Windows machine collects hand-made changes: registry tweaks, environment variables, hosts entries, apps, settings files. None of it is written down, so a new machine takes a day and two machines never match. syscli keeps all of it as JSON files in git. `plan` shows what would change, `apply` makes the change, and most Windows changes can be reverted from backups of the values they replaced.

**Full documentation: [docs/README.md](docs/README.md)** · on the web: [cipherox.com/open-source/syscli](https://cipherox.com/open-source/syscli/)

## New machine

1. Clone the repo.
2. Run `installer\setup.bat`. It asks for administrator rights, sets up `syscli` first (PHP, Composer, its dependencies and PATH), installs packages, then offers each config step. `setup.bat -Yes` takes every default.

Re-running is safe: whatever is already in place is skipped.

## Commands

| Command | What it does |
|---|---|
| `syscli win list` | Windows modules and their on/off state |
| `syscli win plan [only=a,b]` | what would change; changes nothing |
| `syscli win apply [only=a,b]` | apply `config/windows.json` |
| `syscli win revert [only=a,b]` | restore the values from before syscli changed them |
| `syscli win enable <module>` / `disable <module>` | flip a module in config, then apply or revert it |
| `syscli env list\|plan\|apply` | environment variables from `config/env.json` |
| `syscli env set NAME=VALUE [scope=machine] [secret=y]` | save and apply; secrets go to `.local/env.json` |
| `syscli env unset NAME [scope=machine]` | remove from config and Windows |
| `syscli domains list\|plan\|apply` | local domains from `config/domains.json` |
| `syscli domains containers` | running containers, ports and networks |
| `syscli domains add <domain> <port>` | domain to a published port, save and apply |
| `syscli domains add <domain> <container:port>` | domain to a container on `devnet`, save and apply |
| `syscli domains remove <domain>` | save and apply |
| `syscli tools list` | tools in `config/tools.json` and your answers |
| `syscli tools setup` | asks for the directory and each tool, then clones and sets them up |
| `syscli tools install [only=a,b]` | set up with saved answers, or only the named tools |
| `syscli packages list\|plan\|scan\|install` | apps and CLI tools from `config/packages.json` |
| `syscli appsettings list\|plan\|capture\|apply` | app settings kept in git, from `config/app-settings.json` |
| `syscli links plan\|apply` | move folders off C: with junctions from `config/links.json` |
| `syscli doctor` | health report: memory, page file, disks, Docker, crashes |
| `syscli docker reclaim` | give the Docker VM's page cache back to Windows |
| `syscli startup list` | programs that start at login |
| `syscli startup disable <name>` / `enable <name>` | switch one off or on, without deleting it |

## Layout

```text
syscli.bat, cli   the launcher on PATH, and the PHP entry point it runs
config/           what this machine should look like: one JSON file per area      → config/README.md
scripts/          the PowerShell that applies it: one folder per area             → scripts/README.md
src/              the syscli commands (PHP); they edit config and start scripts   → src/README.md
installer/        setup.bat, for a new machine                                    → installer/README.md
tests/            PHP tests of the commands, PowerShell tests of the scripts      → tests/README.md
docs/             the user guide                                                  → docs/README.md
.local/           git-ignored: secrets, per-machine overrides, generated files
```

Each area has the same three parts. For local domains: you edit `config/domains.json`, `scripts/domains/apply.ps1` applies it, and `syscli domains` is the command. [docs/architecture.md](docs/architecture.md#repo-layout) has the table for every area.

Backups of the values syscli replaced are in `%LOCALAPPDATA%\cx_syscli`.

## Adding a Windows feature

1. Add `scripts/windows/modules/<name>.ps1`. Its first line is the description; it takes `-Action` and `-Settings`.
2. Add `"<name>": { "enabled": true }` to `config/windows.json`.
3. Check with `syscli win plan only=<name>`.

## Adding a tool

1. Add an entry to `config/tools.json`: `question`, `default`, and optionally `repo`, `branch`, `directory`, `requires`.
2. If it needs more than a clone, add `scripts/tools/setup/<name>.ps1`; it takes `-Settings`, `-Workspace` and `-Directory`, and must be safe to re-run.

## Tests

```bash
composer check
powershell -NoProfile -ExecutionPolicy Bypass -File tests/scripts.tests.ps1
```

`composer check` runs PHPStan and the PHP tests of the commands. The PowerShell tests use a scratch registry key and scratch files, never real settings.

## License

Apache-2.0

---

[Our open-source projects](https://cipherox.com/open-source/) · [Support our open-source work](https://cipherox.com/support/) · Made by [Cipherox](https://cipherox.com/)
