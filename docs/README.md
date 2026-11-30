# syscli documentation

cx_syscli rebuilds a Windows dev machine from config files and manages it afterwards through one CLI, `syscli`.

Every config file is in `config/`, one per area. The scripts that apply them are in `scripts/`, one folder per area. [How it works](architecture.md#repo-layout) maps each area to its file, script and command.

## Start here

- [Getting started](getting-started.md): set up a new machine, the first commands to run
- [How it works](architecture.md): the repo layout, the shared rules, what runs where
- [Command reference](commands.md): every command and argument

## One guide per area

| Area | Guide | Config file |
|---|---|---|
| Installer | [installer.md](installer.md) | all of them |
| Apps and CLI tools | [packages.md](packages.md) | `config/packages.json` |
| App settings | [app-settings.md](app-settings.md) | `config/app-settings.json` |
| Windows settings | [windows-config.md](windows-config.md) | `config/windows.json` |
| Every Windows module | [windows-modules.md](windows-modules.md) | `scripts/windows/modules/` |
| Page file | [page-file.md](page-file.md) | `page_file` in `config/windows.json` |
| Environment variables | [env.md](env.md) | `config/env.json`, `.local/env.json` |
| Local domains | [domains.md](domains.md) | `config/domains.json` |
| Tools and repos | [tools.md](tools.md) | `config/tools.json` |
| Folder links | [links.md](links.md) | `config/links.json` |
| Machine upkeep | [upkeep.md](upkeep.md) | none |

## When something is wrong

- [Troubleshooting](troubleshooting.md): known failures and their fixes
- [Known gaps](known-gaps.md): what is not built, not tested or not managed
