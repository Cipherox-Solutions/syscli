# Packages

Every app and CLI tool to install on a machine is listed in `packages.config.json`.

```json
{
  "groups": {
    "Cloud and service CLIs": {
      "default": true,
      "packages": ["awscli", "winget:GitHub.cli", "npm:cf", "pip:cfn-lint"]
    }
  }
}
```

`default` says whether the group installs without asking, and is the answer offered during setup.

## Package sources

| Written as | Installed with | Example |
|---|---|---|
| `name` | Chocolatey | `awscli` |
| `winget:Id` | winget | `winget:GitHub.cli` |
| `winget:Id\|Display name` | winget | `winget:Google.Chrome\|Google Chrome` |
| `npm:name` | `npm install -g` | `npm:cf` |
| `pip:name` | `python -m pip install` | `pip:cfn-lint` |
| `composer:name` | `composer global require` | `composer:laravel/installer` |
| `vscode:name` | `code --install-extension` | `vscode:github.copilot-chat` |

Use the display-name form when an app is installed but winget can't match it to its id. Without it, the plan keeps reporting that app as missing.

## Commands

```bash
syscli packages plan
```
```bash
syscli packages install
```
```bash
syscli packages install only="AI CLIs"
```
```bash
syscli packages scan
```

- `plan` lists what's missing and changes nothing.
- `install` installs what's missing from groups with `default: true`, and asks for UAC. With `only=`, it installs the named groups even if they're off.
- `scan` lists tools installed through Chocolatey, npm, pip, Composer or VS Code that aren't in the config. **Run it after installing something new, and add what you want to keep.** It doesn't scan winget or manual installs; compare those with `winget list`.

The installer asks group by group using the same script.

## Adding a CLI tool

1. Install it however you like.
2. Add it to a group in `packages.config.json`.
3. Check it: `syscli packages plan` should not list it.

## Order

Groups install top to bottom, so **Core Dev must stay first**: npm, pip and Composer entries need Node, Python and Composer. An entry whose manager isn't installed yet fails, is listed at the end, and the next run picks it up.

