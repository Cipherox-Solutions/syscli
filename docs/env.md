# Environment variables

## Two files

| File | In git | Holds |
|---|---|---|
| `config/env.json` | yes | normal values |
| `.local/env.json` | no | secrets and per-machine values |

Both have the same shape. The local file is applied second, so it wins:

```json
{
  "user": {
    "vars": { "PIP_CACHE_DIR": "D:\\cache\\pip" },
    "path": ["%USERPROFILE%\\.cargo\\bin"]
  },
  "machine": {
    "vars": {},
    "path": []
  }
}
```

- `user` applies to your account. `machine` applies to everyone and needs UAC.
- `vars` are variables. `path` entries are added to `Path`.

## Commands

```bash
syscli env set API_URL=http://localhost:3000
```
```bash
syscli env set API_KEY=abc123 secret=y
```
```bash
syscli env set JAVA_HOME=C:\java scope=machine
```
```bash
syscli env unset API_URL
```

`set` saves and applies. Values may contain `=`. After editing the JSON by hand, run:

```bash
syscli env plan
```
```bash
syscli env apply
```

Open a new terminal to see changes. Apps that are already open keep their old values.

## Behaviour

- **`%VAR%` references stay as written.** Windows' usual API expands them permanently, so this writes the registry directly and then tells open apps that the environment changed.
- **PATH is only added to.** Entries are compared after expanding variables, ignoring case and a trailing backslash, so nothing gets duplicated. Removing an entry from `config/env.json` doesn't remove it from Windows; edit it out in Windows settings.
- **`unset` removes variables, not PATH entries.** It also removes the name from both config files.
- **A value starting with a drive letter that doesn't exist stops the run,** because a `TEMP` on a missing drive breaks programs. Override it in `.local/env.json`.
- **Output shows names only,** so secrets don't reach logs. A secret passed to `syscli env set` on the command line can still end up in your shell history, so for sensitive values prefer editing `.local/env.json`.
