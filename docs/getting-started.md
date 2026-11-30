# Getting started

All config files are in the repo root, named `*.config.json`.

## What you need

- Windows 11 (built and tested on Home, build 26200)
- An administrator account: you approve UAC prompts along the way
- Internet access
- A GitHub sign-in, if a tool in `tools.config.json` clones a private repo

## Set up a new machine

1. Clone this repo. Any folder works, but keep it there: `syscli` and the page file startup task point at it.
2. Double-click `win_installer\setup.bat`.
3. Approve UAC. The installer asks a question before each step.

To take every default without questions, run this from a terminal:

```bash
win_installer\setup.bat -Yes
```

`-Yes` skips anything that needs an answer from a person, such as your git identity and SSH key. Run the installer again without it to do those.

The installer is safe to re-run. Whatever is already in place is skipped. See [installer.md](installer.md).

## Before you run it on a new machine

These values depend on the machine. The modules that use them are off in the example config; check them before you turn those on:

| File | Value | Why |
|---|---|---|
| `windows.config.json` | `page_file.files`, `bitlocker_off_drives.drives` | drive letters and sizes |
| `windows.config.json` | `wsl_limits.memory`, `wsl_limits.swap_file` | RAM, and a drive for the swap file |
| `windows.config.json` | `docker_config.desktop.CustomWslDistroDir` | a drive with room for Docker's disk |
| `env.config.json` | `TEMP`, `TMP`, cache folders | folders that exist on this machine |
| `links.config.json` | every `to` | a drive with room |
| `tools.config.json` | `workspace` | where your projects live |
| `app_settings.config.json` | everything | settings overwrite the new machine's |

To keep the shared config unchanged, put per-machine Windows values in `.local/windows_config.json`. See [windows-config.md](windows-config.md#per-machine-overrides).

## First commands

Open a new terminal after the installer, so PATH is fresh.

```bash
syscli help
```
```bash
syscli doctor
```
```bash
syscli win plan
```

- `syscli doctor` reports the machine's health and changes nothing.
- `syscli win plan` lists what would change and changes nothing.

## Daily use

The pattern is the same everywhere: edit a JSON file, look at the plan, apply it.

```bash
syscli win disable remove_edge
```
```bash
syscli win plan
```
```bash
syscli win apply
```

Common shortcuts save and apply in one step:

```bash
syscli domains add myapp.local 3000
```
```bash
syscli env set MY_VAR=value
```

## Running without syscli on PATH

From the repo folder, `php cli` does the same thing as `syscli`:

```bash
php cli win list
```

With no arguments, `php cli` opens an interactive menu of commands.
