# syscli documentation

cx_syscli rebuilds a Windows dev machine from config files and manages it afterwards through one CLI, `syscli`.

Every config file is in the repo root, named `*.config.json`.

## Start here

- [Getting started](getting-started.md): set up a new machine, the first commands to run
- [How it works](architecture.md): the repo layout, the shared rules, what runs where
- [Command reference](commands.md): every command and argument

## One guide per area

| Area | Guide | Config file |
|---|---|---|
| Installer | [installer.md](installer.md) | all of them |
| Apps and CLI tools | [packages.md](packages.md) | `packages.config.json` |
| App settings | [app-settings.md](app-settings.md) | `app_settings.config.json` |
| Windows settings | [windows-config.md](windows-config.md) | `windows.config.json` |
| Every Windows module | [windows-modules.md](windows-modules.md) | `windows_config/modules/` |
| Page file | [page-file.md](page-file.md) | `page_file` in `windows.config.json` |
| Environment variables | [env.md](env.md) | `env.config.json`, `.local/env.json` |
| Local domains | [domains.md](domains.md) | `domains.config.json` |
| Tools and repos | [tools.md](tools.md) | `tools.config.json` |
| Folder links | [links.md](links.md) | `links.config.json` |
| Machine upkeep | [upkeep.md](upkeep.md) | none |

## When something is wrong

- [Troubleshooting](troubleshooting.md): known failures and their fixes
- [Known gaps](known-gaps.md): what is not built, not tested or not managed
