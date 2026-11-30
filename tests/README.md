# tests

```bash
composer check
powershell -NoProfile -ExecutionPolicy Bypass -File tests/scripts.tests.ps1
```

| Test | Covers |
|---|---|
| `php/SyscliTest.php` | every command: which script it starts with which parameters, and how it edits config files ( in a temporary folder ) |
| `php/RecordingScriptRunner.php` | records script calls instead of starting PowerShell |
| `scripts.tests.ps1` | the scripts: plan, apply and revert against a scratch registry key and scratch files, the hosts block, tool cloning, folder links, startup switching, and that every Windows module parses |

`composer check` also runs PHPStan at level max. The PowerShell tests need Windows and never touch real settings.
