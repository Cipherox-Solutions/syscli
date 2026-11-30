# App settings

Keeps app settings in git, so a new machine gets them too.

`config/app-settings.json` lists the files, and the copies live in `config/app-settings/`.

```json
{
  "files": {
    "gitconfig": { "enabled": true, "path": "%USERPROFILE%\\.gitconfig" }
  }
}
```

The key is the file's name in the repo, and `path` is where it lives on a machine.

## What it can manage

Any settings file at a fixed path. The example config lists none, so nothing is overwritten until you add your own. Typical ones: Claude Code `settings.json` and `CLAUDE.md`, `.gitconfig`, `.npmrc`, `.aws/config`, VS Code settings, Sublime Text preferences, Windows Terminal settings, PowerToys general settings.

PowerToys keeps each utility's settings in its own folder. Only the general file is managed.

## Commands

```bash
syscli appsettings list
```
```bash
syscli appsettings capture
```
```bash
syscli appsettings plan
```
```bash
syscli appsettings apply
```

- `capture`: machine to repo. Run it after changing a setting you want to keep, then commit.
- `plan`: what `apply` would overwrite on this machine.
- `apply`: repo to machine. The first time it overwrites a file, the original goes to `%LOCALAPPDATA%\cx_syscli\app_settings_backup`.

**Each side overwrites the other,** so capture before apply if this machine has changes you want to keep.

## Secrets

`capture` refuses a file with something that looks like a credential: a token, password, API key or private key next to a value. It reports the file and doesn't copy it. Credentials such as `.aws/credentials` aren't listed and must stay that way.

This is a pattern check, so it can miss a credential in an unusual form. Look over the diff before committing.

Keep your copy of the repo private once it holds captured settings: they include your git email and machine paths.

## Adding a file

1. Add an entry to `config/app-settings.json`.
2. Run `syscli appsettings capture`.
3. Commit the new file in `config/app-settings/`.
