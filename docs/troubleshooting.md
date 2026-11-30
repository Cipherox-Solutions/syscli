# Troubleshooting

## syscli is not recognised

The terminal was opened before PATH changed. Open a new one. If it still fails, run `php cli win list` from the repo folder, or re-run the installer.

## Docker hangs at start, and `docker` commands never return

`docker-ai` processes pile up and `syscli doctor` says the engine isn't answering. Stale sockets are the known cause. This stops every running stack:

1. Stop all Docker Desktop processes.
2. Rename `%LOCALAPPDATA%\Docker\run` and `%LOCALAPPDATA%\docker-secrets-engine`.
3. Start Docker Desktop.

## Machine runs out of memory, or Docker crashes

1. Run `syscli doctor` and look at free commit and the page file section.
2. Check whether the Docker VM dominates. `wsl_limits.memory` caps it; on 15 GB of RAM, 11 GB leaves Windows about 4 GB.
3. Run `syscli docker reclaim`.

## Page file shows TEMPORARY or NOT active

See [page-file.md](page-file.md). Read `C:\ProgramData\cx_syscli\page_files.log` first. If the task's line is missing, re-install it with `syscli win apply only=page_file_at_startup`. It also has to be re-applied if the repo folder moves.

## `syscli domains apply` fails, or says port 80 is in use

Another container holds port 80:

```bash
docker ps --filter publish=80
```

Change that project to a high port. If Docker itself isn't running, start it first.

## A domain opens a blank page

The proxy returns an empty page for a name with no route. Check the spelling with `syscli domains list`.

## A domain returns 502

The proxy has a route but the target isn't answering. Check the container is running with `syscli domains containers`. For `container:port`, it must be on `devnet`.

## A domain redirects to another address

The app stores its own URL, as WordPress does. Set it to match the domain.

## remove_bloatware warns "dism cannot read provisioned apps"

DISM's Appx provider is denied on this machine (`0x80070005` in `C:\Windows\Logs\DISM\dism.log`). Apps are still removed for existing users, but new accounts may get them.

## "Could not create a restore point"

System Protection may be off, or the drive may be short of space. Fix that, or set `restore_point` to `false` in `config/windows.json`.

## An app removed by mistake

Reinstall it from the Microsoft Store, then remove it from `packages` in `remove_bloatware` so the next apply leaves it alone.

## Undoing everything

```bash
syscli win revert
```

For anything worse, use **System Restore** and pick a `cx_syscli win apply` point.

## Where to look

| What | Where |
|---|---|
| Last elevated output | `%LOCALAPPDATA%\cx_syscli\last_elevated_run.log` |
| Original values | `%LOCALAPPDATA%\cx_syscli\windows_backup.json` |
| Page file task | `C:\ProgramData\cx_syscli\page_files.log` |
| Proxy | `docker logs cx_domains-proxy-1` |
| DISM | `C:\Windows\Logs\DISM\dism.log` |
