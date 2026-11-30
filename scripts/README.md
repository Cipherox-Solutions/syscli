# scripts

The PowerShell that does the work. Each folder applies one config file from [`../config`](../config/README.md); the PHP commands in [`../src`](../src/README.md) start these scripts and hold no Windows logic themselves.

| Folder | Reads | Does |
|---|---|---|
| `windows/` | `config/windows.json` | `run.ps1` is the engine: it runs each module in `modules/` with `-Action plan`, `apply` or `revert`. `create_missing_page_files.ps1` runs at boot from the page file startup task. |
| `env/` | `config/env.json`, `.local/env.json` | sets user and machine variables and adds PATH entries |
| `domains/` | `config/domains.json` | writes a managed block in the hosts file and the Caddyfile of the proxy in `docker-compose.yml` |
| `links/` | `config/links.json` | moves folders off C: and leaves a junction at the old path |
| `packages/` | `config/packages.json` | installs through Chocolatey, winget, npm, pip, Composer and VS Code |
| `app-settings/` | `config/app-settings.json` | copies settings files from `config/app-settings/` to the machine, or captures them back |
| `tools/` | `config/tools.json`, `.local/tools.json` | `run.ps1` clones each tool; `setup/<tool>.ps1` does what a clone alone does not |
| `system/` | nothing | `doctor` (health report), `startup` (login programs), `docker_reclaim` (Docker VM memory) |
| `lib/` | | `common.ps1`, dot-sourced by every script: JSON, registry, services, tasks, backups, elevation, dry-run |

## Rules every script follows

- **Plan first.** `plan` runs the same code as `apply` with a dry-run flag on, so it shows what would really change.
- **Back up before changing.** A Windows module saves the first value it replaces under `%LOCALAPPDATA%\cx_syscli`, and `syscli win revert` restores it. App settings keep their originals there too.
- **Elevate only when needed.** A script that needs administrator rights re-launches itself through UAC.
- **Safe to re-run.** What is already right is skipped.
- **Fail loudly.** A failure prints its reason and the exit code is non-zero.

## A new Windows module

1. Add `windows/modules/<name>.ps1`. Its first line is a `#` comment saying what it does; it takes `-Action` and `-Settings`.
2. Add `"<name>": { "enabled": true }` to `config/windows.json`.
3. Check it with `syscli win plan only=<name>`.

The tests in `tests/scripts.tests.ps1` parse every module file, so a typo fails there first.
