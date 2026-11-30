# How it works

## The layers

```text
you ──▶ syscli.bat ──▶ cli (PHP) ──▶ src/Command/<Name>Command.php
                                          │
                                          ▼
                              src/PowerShellScriptRunner.php
                                          │
                                          ▼
                     scripts/<area>/*.ps1 ──────────▶ scripts/lib/common.ps1
                          │                                      │
                          ▼                                      ▼
         config/<area>.json + .local overrides     registry, services, tasks, files

installer/setup.bat ──▶ setup-source.ps1 ──▶ the same PowerShell scripts
```

- **PHP commands** parse arguments and edit JSON. They hold no Windows logic. They are built on phpcli (`cipherox/phpcli`), which parses the command line, asks for missing arguments and generates the help.
- **PowerShell scripts** do the actual work.
- **JSON files** are the source of truth.

## Repo layout

Three kinds of thing, each in its own folder: what you edit (`config/`), what does the work (`scripts/`), and the command line in front of it (`src/`).

```text
syscli.bat, cli        the launcher on PATH, and the PHP entry point it runs
config/                what this machine should look like: one JSON file per area
  app-settings/        copies of app settings files, captured from a machine
scripts/               the PowerShell that reads config/ and changes Windows
  lib/common.ps1       shared helpers: registry, services, tasks, backups, elevation
  windows/             the Windows engine (run.ps1) and one file per module (modules/)
  env/ domains/ links/ packages/ app-settings/ tools/   one folder per area, named like its config file
  system/              doctor, startup, docker reclaim: reports and upkeep, no config
src/                   the syscli commands (PHP, on phpcli); no Windows logic
installer/             setup.bat for a new machine
tests/                 PHP tests of the commands, PowerShell tests of the scripts
docs/                  this documentation
.local/                git-ignored: secrets, per-machine overrides, generated files
```

| Area | Config | Script | Command |
|---|---|---|---|
| Windows settings | `config/windows.json` | `scripts/windows/run.ps1` | `syscli win` |
| Environment variables | `config/env.json`, `.local/env.json` | `scripts/env/apply.ps1` | `syscli env` |
| Local domains | `config/domains.json` | `scripts/domains/apply.ps1` | `syscli domains` |
| Folder links | `config/links.json` | `scripts/links/apply.ps1` | `syscli links` |
| Apps and CLI tools | `config/packages.json` | `scripts/packages/apply.ps1` | `syscli packages` |
| App settings | `config/app-settings.json`, `config/app-settings/` | `scripts/app-settings/apply.ps1` | `syscli appsettings` |
| Tools and repos | `config/tools.json`, `.local/tools.json` | `scripts/tools/run.ps1`, `setup/<tool>.ps1` | `syscli tools` |
| Upkeep | none | `scripts/system/` | `syscli doctor`, `startup`, `docker` |

In `src/`: `Syscli.php` lists the commands, `Command/` has one class per command (`ScriptActionCommand` is the base of those that hand an action to a script), and `PowerShellScriptRunner.php` starts a script with `-Name value` parameters.

## Rules every part follows

**Plan before apply.** Every plan runs the same code with a dry-run flag on, so a plan shows what apply would really do.

**Elevate only when needed.** Scripts that need administrator rights re-launch themselves through UAC. The elevated window is hidden, so its output goes to `%LOCALAPPDATA%\cx_syscli\last_elevated_run.log` and is printed back to your terminal.

**Fail loudly.** A failure prints a reason and the exit code is non-zero. A failed Windows module does not stop the others, but it is listed at the end.

**Safe to re-run.** Anything already right is skipped.

**Secrets stay out of git.** They live in `.local/`, and output shows their names, never their values.

## Where state lives

| Location | What is there |
|---|---|
| `%LOCALAPPDATA%\cx_syscli\windows_backup.json` | original registry values, services, tasks and startup entries |
| `%LOCALAPPDATA%\cx_syscli\wslconfig.original` | your `.wslconfig` before the first change |
| `%LOCALAPPDATA%\cx_syscli\docker_desktop.original.json`, `docker_daemon.original.json` | Docker settings before the first change |
| `%LOCALAPPDATA%\cx_syscli\last_elevated_run.log` | output of the last elevated run |
| `%ProgramData%\cx_syscli\page_files.log` | what the page file startup task did at each boot |
| `.local\env.json` | secret environment variables |
| `.local\tools.json` | your projects directory and tool answers |
| `.local\windows.json` | per-machine Windows overrides |
| `.local\domains\Caddyfile` | generated proxy config |
| `%LOCALAPPDATA%\cx_syscli\app_settings_backup\` | app settings as they were before the first apply |

If you delete the backup files, `syscli win revert` has nothing to restore from.

## Adding a new command

1. Add `src/Command/<Name>Command.php`. A command whose first word is an action for one script extends `ScriptActionCommand` and lists `actions()`, `script()` and `defaultAction()`; any other extends `Cipherox\PhpCli\Command` and implements `run()`.
2. Add it to `src/Syscli.php`.
3. Add a case to `tests/php/SyscliTest.php`.

`syscli help` and the menu pick it up from there.

## Tests

```bash
composer check
powershell -NoProfile -ExecutionPolicy Bypass -File tests/scripts.tests.ps1
```

`composer check` runs PHPStan at level max and the PHP tests. They record script calls instead of starting PowerShell, and edit config files in a temporary folder.

The tests use a scratch registry key and scratch files, never real settings. They cover:

- plan, apply and revert, including dry-run inside a child module
- hosts block handling and domain target validation
- tool cloning and requirements
- folder links and startup switching
- that every module file parses
