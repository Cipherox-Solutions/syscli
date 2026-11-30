# How it works

## The layers

```text
you ──▶ syscli.bat ──▶ cli (PHP) ──▶ src/Command/<Name>Command.php
                                          │
                                          ▼
                              src/PowerShellScriptRunner.php
                                          │
                                          ▼
                     PowerShell script in *_config ──▶ windows_config/lib/common.ps1
                          │                                      │
                          ▼                                      ▼
            *.config.json + .local overrides     registry, services, tasks, files

win_installer/setup.bat ──▶ setup-source.ps1 ──▶ the same PowerShell scripts
```

- **PHP commands** parse arguments and edit JSON. They hold no Windows logic. They are built on phpcli (`cipherox/phpcli`), which parses the command line, asks for missing arguments and generates the help.
- **PowerShell scripts** do the actual work.
- **JSON files** are the source of truth.

## Repo layout

| Path | What it holds |
|---|---|
| `syscli.bat` | launcher that runs `php cli`; this folder goes on PATH |
| `cli` | PHP entry point: loads `vendor/` and runs the application |
| `src/Syscli.php` | the list of commands |
| `src/Command/` | one class per command; `ScriptActionCommand` is the base of those that hand an action to a script |
| `src/PowerShellScriptRunner.php` | starts a PowerShell script with `-Name value` parameters |
| `composer.json` | the PHP dependencies; `composer install --no-dev` puts them in `vendor/` |
| `win_installer/` | `setup.bat`, `setup-source.ps1` |
| `packages_config/` | installs packages |
| `app_settings/` | settings script; copies are in `app_settings/files/` |
| `*.config.json` | **every config file, in the repo root** |
| `windows_config/run.ps1` | the Windows engine |
| `windows_config/modules/` | one PowerShell file per feature |
| `windows_config/lib/common.ps1` | shared helpers, used by every PowerShell script here |
| `windows_config/lib/create_missing_page_files.ps1` | run by the page file startup task |
| `env_config/` | applies environment variables |
| `domains_config/` | applies domains, the proxy's compose file |
| `tools_config/` | engine and per-tool scripts |
| `links_config/` | applies folder links |
| `system_config/` | `doctor`, `docker reclaim`, `startup` |
| `tests/` | PowerShell tests against scratch registry keys and files; `tests/php/` tests the commands |
| `docs/` | this documentation |
| `.local/` | git-ignored: secrets, per-machine overrides, generated files |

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
| `.local\windows_config.json` | per-machine Windows overrides |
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
powershell -NoProfile -ExecutionPolicy Bypass -File tests/windows_config.tests.ps1
```

`composer check` runs PHPStan at level max and the PHP tests. They record script calls instead of starting PowerShell, and edit config files in a temporary folder.

The tests use a scratch registry key and scratch files, never real settings. They cover:

- plan, apply and revert, including dry-run inside a child module
- hosts block handling and domain target validation
- tool cloning and requirements
- folder links and startup switching
- that every module file parses
