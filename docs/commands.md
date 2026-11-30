# Command reference

Arguments are either plain words or `name=value`. Exit code 0 means success and anything else means failure.

"UAC" below means you get an administrator prompt.

## syscli win

Windows settings. Guide: [windows-config.md](windows-config.md).

| Command | What it does | UAC |
|---|---|---|
| `syscli win list` | every module, on or off, with its description | no |
| `syscli win plan` | what would change for the whole config | no |
| `syscli win plan only=a,b` | the same, for the named modules | no |
| `syscli win apply` | applies enabled modules, reverts disabled ones that were applied | yes |
| `syscli win apply only=a,b` | applies the named modules, even if they are off in config | yes |
| `syscli win revert` | restores original values for all modules | yes |
| `syscli win revert only=a,b` | the same, for the named modules | yes |
| `syscli win enable <module>` | sets `enabled: true` in `windows.config.json`, then applies that module | yes |
| `syscli win disable <module>` | sets `enabled: false` in `windows.config.json`, then reverts that module | yes |

## syscli env

Environment variables. Guide: [env.md](env.md).

| Command | What it does | UAC |
|---|---|---|
| `syscli env list` | configured variables; secrets are masked | no |
| `syscli env plan` | what would change, by name | no |
| `syscli env apply` | applies the config to Windows | if `machine` scope has content |
| `syscli env set NAME=VALUE` | saves to `env.config.json` and applies | as above |
| `syscli env set NAME=VALUE secret=y` | saves to `.local/env.json` and applies | as above |
| `syscli env set NAME=VALUE scope=machine` | system-wide variable | yes |
| `syscli env unset NAME` | removes from config and Windows | no |
| `syscli env unset NAME scope=machine` | the same, system-wide | yes |

## syscli domains

Local domains. Guide: [domains.md](domains.md).

| Command | What it does | UAC |
|---|---|---|
| `syscli domains list` | configured domains | no |
| `syscli domains plan` | whether the hosts file and proxy config would change | no |
| `syscli domains apply` | updates the hosts file, starts or restarts the proxy | if hosts changes |
| `syscli domains containers` | running containers, their ports and networks | no |
| `syscli domains add <domain> <port>` | routes to a published port, saves and applies | if hosts changes |
| `syscli domains add <domain> <container:port>` | routes to a container on `devnet`, saves and applies | if hosts changes |
| `syscli domains remove <domain>` | removes, saves and applies | if hosts changes |

## syscli tools

Tools and repos. Guide: [tools.md](tools.md).

| Command | What it does |
|---|---|
| `syscli tools list` | the workspace, each tool and your saved answer |
| `syscli tools setup` | asks for the directory and each tool, then sets them up |
| `syscli tools install` | sets up using saved answers, without asking |
| `syscli tools install only=a,b` | sets up only the named tools, plus what they require |

## syscli packages

Apps and CLI tools. Guide: [packages.md](packages.md).

| Command | What it does | UAC |
|---|---|---|
| `syscli packages list` | groups and their packages | no |
| `syscli packages plan` | what is missing | no |
| `syscli packages scan` | installed tools not in the config | no |
| `syscli packages install` | installs what is missing, for groups that are on | yes |
| `syscli packages install only="Group"` | installs one group, even if it is off | yes |

## syscli appsettings

App settings in git. Guide: [app-settings.md](app-settings.md).

| Command | What it does |
|---|---|
| `syscli appsettings list` | managed files |
| `syscli appsettings plan` | what apply would overwrite |
| `syscli appsettings capture` | copies settings from the machine to the repo |
| `syscli appsettings apply` | copies settings from the repo to the machine |

## syscli links

Folder links. Guide: [links.md](links.md).

| Command | What it does |
|---|---|
| `syscli links plan` | what would move or link |
| `syscli links apply` | moves folders and creates the junctions |

## syscli doctor

Read-only health report. Exit code 1 if it finds a problem. Guide: [upkeep.md](upkeep.md).

## syscli docker

| Command | What it does |
|---|---|
| `syscli docker reclaim` | gives the Docker VM's page cache back to Windows |

## syscli startup

| Command | What it does |
|---|---|
| `syscli startup list` | programs that start at login, on or off |
| `syscli startup disable <name>` | stops one starting, without deleting it |
| `syscli startup enable <name>` | lets it start again |

Names with spaces need quotes: `syscli startup enable "Docker Desktop"`.

## syscli help

| Command | What it does |
|---|---|
| `syscli` | a menu: pick a command, then each of its arguments (Esc quits) |
| `syscli help` | one line per command |
| `syscli help win` or `syscli win --help` | usage and arguments of one command |

A wrong call, such as an unknown action or a missing word, prints the problem and `Run: syscli help <command>`, and exits with code 2.
