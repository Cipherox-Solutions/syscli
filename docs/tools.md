# Tools and repos

`syscli tools setup` asks where your projects live and which tools you want, then clones and sets up each one.

```
Directory for your projects [C:\src]:
Set up the local domain manager (somename.local goes to a container)? (y/n) [y]:
```

Your answers are saved in `.local/tools.json` and become the defaults next time.

## The tools

### local_domains

Runs `syscli domains apply`. See [domains.md](domains.md). Needs Docker running.

Any other tool is an entry in `config/tools.json`, with an optional setup script.

## Adding a repo

For a repo that only needs cloning, an entry in `config/tools.json` is enough:

```json
"my-app": {
  "question": "Clone my-app?",
  "default": false,
  "repo": "https://github.com/your-org/my-app.git",
  "branch": "dev",
  "directory": "my-app"
}
```

| Field | Required | Meaning |
|---|---|---|
| `question` | yes | what setup asks |
| `default` | yes | the answer if you press Enter, or use `-Yes` |
| `repo` | no | clone URL |
| `branch` | no | branch to clone |
| `directory` | with `repo` | folder inside the workspace |
| `requires` | no | tools that must be set up first |

## Adding setup steps

Add `scripts/tools/setup/<name>.ps1`. It runs after the clone:

```powershell
# One line saying what it does
param($Settings, [string]$Workspace, [string]$Directory)

Add-UserPathEntry (Join-Path $Directory 'bin')
```

It must be safe to run again, and should `throw` on failure.

## Behaviour

- **Order:** tools run in the order listed in `config/tools.json`, so list a requirement before what needs it.
- **Requirements:** choosing a tool adds what it requires.
- **Existing folders:** a clone of the same repo is left alone and **not pulled**. A folder with other content, or a clone of a different repo, stops that tool with an error.
- **Failures:** one failed tool doesn't stop the others, and the exit code is 1.
