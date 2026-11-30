# Machine upkeep

## syscli doctor

A read-only report. Exit code 1 means it found a problem.

| Section | PROBLEM when |
|---|---|
| Memory | free RAM under 1 GB, or free commit under 3 GB |
| Page file | a file is temporary, or a configured file isn't active |
| Disks | a fixed drive has under 10 GB free |
| Docker | the engine doesn't answer within 15 seconds |
| Crashes | any unclean restart or bugcheck in the last 7 days |
| Windows config | `win plan` has changes pending |

**Free commit** is what matters for "out of memory": how much the limit of RAM plus page files has left. Programs fail when it runs out, even with RAM free.

It also lists the top five memory users, and the Docker VM's size when Docker is up.

A Docker PROBLEM is expected if you simply haven't started Docker. A crash stays flagged until it's over 7 days old.

## syscli docker reclaim

The Docker VM keeps files in cache, often 3 to 5 GB of your RAM. This gives that memory back to Windows and prints the before and after. It's harmless to running containers.

`wsl_limits` also sets `autoMemoryReclaim=dropCache`, which does this automatically over time.

## syscli startup

Lists programs that start at login, from your `Run` key and Startup folder, and switches them on or off.

```bash
syscli startup list
```
```bash
syscli startup disable Discord
```

It uses the same switch as Task Manager's Startup tab, so nothing is deleted and both tools show the same state. Changes apply at the next login.

Not covered: machine-wide startup entries (`HKLM`), scheduled tasks and services.
