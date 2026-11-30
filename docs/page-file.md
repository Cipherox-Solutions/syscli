# Page file

The current setup is unusual, for reasons found by testing on the original machine. Read this before changing it.

## Current setup

| Drive | Size | Who creates it |
|---|---|---|
| C | fixed 2 GB | Windows, at boot |
| E | 24 to 32 GB | the startup task, seconds after boot |

With 15.3 GB of RAM, the limit (RAM plus page files) is about 41 GB.

## Why it's like this

1. **Only D and E configured.** Windows ignored them and created a temporary page file on C, the size of RAM, which also took disk space on an already tight C drive.
2. **BitLocker off on E didn't fix it.** BitLocker's automatic unlock looked like the cause, but with E decrypted the temporary file was still there.
3. **A small page file on C removed the temporary file,** apparently because Windows wants one on the system drive. That is inferred from behaviour, not stated in any log.
4. **E still doesn't load at boot, even when healthy and decrypted.** No log says why. Creating it seconds later with the same system call works, and that is what the startup task does.

## The three modules

- `page_file` writes the `PagingFiles` registry value that Windows reads at boot. It writes the registry directly, because WMI refuses to create new entries on this machine.
- `page_file_at_startup` installs a task that runs as SYSTEM at startup. It reads `PagingFiles`, and creates any file that isn't active with `NtCreatePagingFile`.
- `page_file_encryption` protects page file contents on an unencrypted drive.

## Checking it

```bash
syscli doctor
```

The Page file section must show every configured file as active, and nothing as TEMPORARY.

What the task did at each boot is in `C:\ProgramData\cx_syscli\page_files.log`:

```
2026-10-31T04:35:13 created: e:\pagefile.sys
2026-10-31T04:35:13 already active: c:\pagefile.sys
```

## Changing sizes or drives

1. Edit `page_file.files` in `config/windows.json`.
2. Run `syscli win apply only=page_file`.
3. Restart.

Keep an entry on C. Leaving it out brings back the large temporary file.

A page file removed from the config may leave its old file on disk. If so, delete it yourself.

## BitLocker on E

E is decrypted from the earlier attempt. That is not known to be required any more: the task runs after Windows is up, so E may work encrypted. It has not been tested. If you want E encrypted again:

1. Run `syscli win disable bitlocker_off_drives`.
2. Run `manage-bde -on E:` in an elevated terminal, then `manage-bde -autounlock -enable E:`.
3. Once encryption finishes, restart and run `syscli doctor`.

If E then fails to load because it isn't unlocked in time, the log will show `FAILED`.
