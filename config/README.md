# config

What this machine should look like. One JSON file per area; the scripts in [`../scripts`](../scripts/README.md) read them and make Windows match.

| File | Holds | Applied by | Guide |
|---|---|---|---|
| `windows.json` | every Windows module, on or off, with its settings | `syscli win apply` | [windows-config.md](../docs/windows-config.md), [windows-modules.md](../docs/windows-modules.md) |
| `env.json` | user and machine environment variables and PATH entries | `syscli env apply` | [env.md](../docs/env.md) |
| `domains.json` | local domains, each to a port or a container | `syscli domains apply` | [domains.md](../docs/domains.md) |
| `links.json` | folders moved off C:, with a junction at the old path | `syscli links apply` | [links.md](../docs/links.md) |
| `packages.json` | apps and CLI tools, in groups | `syscli packages install` | [packages.md](../docs/packages.md) |
| `app-settings.json` | which app settings files are kept, and where each one lives | `syscli appsettings apply` | [app-settings.md](../docs/app-settings.md) |
| `app-settings/` | the kept copies of those files, written by `syscli appsettings capture` | | |
| `tools.json` | repositories to clone and set up, with the question asked for each | `syscli tools setup` | [tools.md](../docs/tools.md) |

## Rules

- Edit these files by hand or through a command (`syscli win enable <module>`, `syscli env set`, `syscli domains add`). Commands keep the layout you wrote.
- Run the area's `plan` after an edit: it shows what `apply` would change, and changes nothing.
- Secrets never go here. `syscli env set NAME=VALUE secret=y` writes them to the git-ignored `.local/env.json`.
- A value that differs on one machine goes in `.local/`, not here. `.local/windows.json` replaces whole module entries of `windows.json` on that machine only.
