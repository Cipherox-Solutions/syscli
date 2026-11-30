# Folder links

Moves big folders off a full drive. A junction stays at the old path, so programs keep working without knowing.

## Config

`config/links.json`:

```json
{
  "links": [
    { "enabled": true, "from": "%USERPROFILE%\\.cargo", "to": "E:\\offload\\Users\\%USERNAME%\\.cargo" }
  ]
}
```

`from` is the path programs use, and `to` is where the files really live. Both may contain `%VAR%` references.

The example config has one entry, off: `.cargo` moved to `D:\cache`. Turn it on, or add your own, once the drive exists.

## Commands

```bash
syscli links plan
```
```bash
syscli links apply
```

## What apply does

| Situation at `from` | Result |
|---|---|
| already links to `to` | nothing |
| nothing there | creates `to` and links to it |
| a real folder | moves its contents to `to`, then links |
| links somewhere else | stops with an error |
| a file | stops with an error |

## Good to know

- **Close programs using a folder first.** A file in use fails the move. Files already moved stay at `to`, so close the program and run again.
- **Don't delete `from` thinking it's a copy.** It's a link, and tools that follow links can delete the real files. To remove only a link, use `rmdir` on it.
- **Moving `.claude`:** close Claude completely, set `enabled` to `true`, and run `syscli links apply` from a separate terminal.
