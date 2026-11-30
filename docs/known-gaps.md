# Known gaps

What is not built, not tested or not managed. Remove a line when it's done.

## Not built

- **One example tool:** `tools.config.json` ships with `local_domains` only; add your own repos.
- **CI for the PowerShell tests:** they need a Windows runner; CI runs the PHP checks only.
- **Removing PATH entries from config:** entries can only be added.
- **`cipherox/phpcli` is not on Packagist yet:** Composer fetches it from its public GitHub repo, listed in `composer.json`. GitHub limits anonymous API calls, so many installs in an hour can make Composer ask for a token.
- **PowerToys utilities:** only its general settings file is captured.

## Not tested on a real machine

- `syscli packages install` for Chocolatey, npm, pip and VS Code entries; winget and Composer entries have installed for real
- `syscli appsettings apply`; `capture` ran for real, `apply` only on scratch files
- `tools_config/tools/local_domains.ps1` itself; the `domains apply` it calls is tested
- The yes/no prompts in `syscli tools setup` and the installer; tests use `-Yes`
- `win_installer\setup.bat`, end to end
- `remove_edge`'s uninstall step, because Edge isn't on this machine; only its reinstall block was applied
- `remove_onedrive`
- `alternative_file_manager`
- Page file on an encrypted E
- `syscli win revert` on real settings; revert logic is tested only on scratch keys

## Known limitations

- [page-file.md](page-file.md) describes the original machine's findings; another machine may not need all of it.
- Moving the repo folder needs `syscli win apply only=page_file_at_startup`, and a new PATH entry from the installer.
- Windows updates can bring back apps or reset settings. `syscli win plan` shows anything that changed.
- `syscli startup` doesn't cover machine-wide entries.
- `syscli packages scan` doesn't cover winget or manual installs.
- `remove_edge` may fail if a future Edge setup stops honouring its workaround; it then reports that `msedge.exe` is still there.
