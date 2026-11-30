# src

The `syscli` command line, in PHP on [phpcli](https://github.com/Cipherox-Solutions/phpcli). The commands parse arguments, edit the files in `config/` and start the scripts in [`../scripts`](../scripts/README.md); none of them changes Windows directly.

| File | Role |
|---|---|
| `Syscli.php` | the list of commands; `syscli help` and the menu come from it |
| `Command/<Name>Command.php` | one class per command |
| `Command/ScriptActionCommand.php` | base of the commands whose first word is an action for one script |
| `ScriptRunner.php`, `PowerShellScriptRunner.php` | start a script with `-Name value` parameters; tests swap in a recorder |
| `JsonFile.php` | reads and writes `config/*.json`, keeping the layout people edit by hand |
| `Repository.php` | finds every file from the repository root |

## A new command

1. Add `Command/<Name>Command.php`. A command that hands an action to one script extends `ScriptActionCommand` and lists `actions()`, `script()` and `defaultAction()`; any other extends `Cipherox\PhpCli\Command` and implements `run()`.
2. Add it to `Syscli.php`.
3. Add a case to `tests/php/SyscliTest.php`.
