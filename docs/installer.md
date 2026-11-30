# Installer

**Run:** `win_installer\setup.bat`, or `win_installer\setup.bat -Yes` to take defaults.

It asks for administrator rights by itself. It is safe to re-run.

## What it does, in order

1. **Chocolatey:** installs it if missing.
2. **syscli:** installs PHP if missing and turns on its mbstring and openssl extensions, installs Composer, runs `composer install --no-dev` for the PHP dependencies, adds this repo to your user PATH, then checks that `syscli` runs. This comes first so the CLI exists even if a later step fails.
3. **Packages:** asks once per group in `packages.config.json`, and skips what is installed. See [packages.md](packages.md).
4. **WSL:** installs Ubuntu if WSL is not set up.
5. **Git and SSH:** asks for your name and email if unset, and offers an SSH key if you have none. `-Yes` skips these.
6. **Folder links:** shows the plan, then applies `links.config.json`.
7. **Tools:** runs `syscli tools setup`.
8. **App settings:** shows what would be overwritten, then applies. See [app-settings.md](app-settings.md).
9. **Environment variables:** applies `env.config.json`.
10. **Windows settings:** shows the plan, then applies `windows.config.json`.

A failed step doesn't stop the rest. Failures are listed at the end and the exit code is 1.

## The package list

`packages.config.json` is a set of named groups, each installed or skipped as a whole. See [packages.md](packages.md) for the format and sources.

## Order and restarts

The script refreshes PATH inside its own session, so tools installed earlier are usable by later steps.

A restart is needed at the end for WSL, the page file and several Windows settings.

Docker Desktop must be running for the `local_domains` tool and any other tool that starts containers. On a brand-new machine it usually isn't yet, so those may fail on the first pass. Start Docker, then run:

```bash
syscli tools install
```
