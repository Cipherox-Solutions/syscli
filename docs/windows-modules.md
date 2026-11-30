# Windows modules

Each section is one file in `scripts/windows/modules/`. **Revert** says what `syscli win revert only=<name>` does.

"On" or "off" is the state in the example `config/windows.json`. The modules that remove apps, decrypt drives or need values for one machine (drives, RAM, folders) ship off: check their settings, then turn them on with `syscli win enable <name>`. See each module file for the exact registry paths.

## Search and keyboard

### web_search_off (on)
Start search finds local apps and files only.
- Turns off Bing and web results, search suggestions, the dynamic search box and Cortana.
- Takes effect after signing out.
- Revert: restores the values.

### print_screen_no_snipping (on)
Print Screen no longer opens Snipping Tool, so Lightshot can use it. It doesn't install Lightshot; the installer does (`Utilities` group).
- Revert: restores the value.

## Taskbar and Start menu

### taskbar_layout (on)
- Start and icons on the left
- No search box, Task View, Chat, Copilot button or Widgets
- End Task added to the taskbar's right-click menu
- Revert: restores the values.

### start_menu_cleanup (on)
Removes the Recent section, recommendations, account notifications and the phone panel. It can't remove pins: those mostly vanish when `remove_bloatware` removes the apps, and the rest are unpinned by hand.
- Revert: restores the values.

### win_key_command_palette (off)
Pressing Win on its own opens PowerToys Command Palette instead of Start. Win+E, Win+R, Win+L and the other Win shortcuts still work.
- Windows lets no app bind the Win key alone, so the module writes a small AutoHotkey v2 script to the Startup folder (`cx_syscli_win_key_command_palette.ahk`) and starts it.
- `palette_hotkey`: Command Palette's activation shortcut, in AutoHotkey syntax. Its default, Win+Alt+Space, is `#!{Space}`; change both together.
- Needs AutoHotkey v2 and PowerToys, both in the `Utilities` package group. Fails if AutoHotkey is missing.
- Clicking the taskbar Start button or Ctrl+Esc still opens Start.
- Revert: stops the script and deletes it.

## AI, telemetry and ads

### ai_features_off (on)
Turns off Copilot, Recall, Click to Do, the Settings agent, and the AI features in Paint and Notepad.
- Revert: restores the values.

### telemetry_off (on)
- Telemetry policy at its lowest. Home treats it as "Required" rather than fully off.
- Activity history, feedback prompts and inventory collection off
- Error reporting off, and peer-to-peer update sharing off
- Services `DiagTrack` and `dmwappushservice` disabled
- Four telemetry scheduled tasks disabled, and two more if present

**Windows Update and Defender are deliberately left on.**
- Revert: restores values, services and tasks.

### ads_and_suggestions_off (on)
Turns off silent app installs, suggested apps, tips, the advertising ID, sync provider ads, "finish setting up" prompts and consumer features.
- Revert: restores the values.

## Apps

### remove_bloatware (off)
Uninstalls the Store apps in its `packages` list for all users. Edit the list to choose.
- Also removes them for future accounts where the machine allows it. On the original machine DISM is denied, so it warns and new accounts may still get these apps.
- One failed app doesn't stop the rest.
- Not on the list, so kept: Store, Notepad, Terminal, Calculator, Photos, Paint, Snipping Tool, Teams, WhatsApp.
- Revert: nothing returns automatically. Reinstall from the Store.

### remove_edge (off)
Uninstalls Edge if present, removes its shortcuts, and blocks it from reinstalling through two EdgeUpdate settings. **Keeps WebView2**, because other apps need it to run.
- On a new machine, `syscli win apply` or the installer runs this with no extra steps.
- Uses a known workaround for Edge's refusal to uninstall outside the EEA. It isn't tested here, because Edge was already gone.
- Revert: removes the block. Get Edge back with `winget install Microsoft.Edge`.

### remove_onedrive (off)
Uninstalls OneDrive and blocks its sync. Off by default: first make sure none of your files exist only in the cloud.
- Revert: removes the block. Get it back with `winget install Microsoft.OneDrive`.

### startup_cleanup (on)
Removes login entries from `HKCU\...\Run` that match `remove_name_patterns`. It's set to `MicrosoftEdgeAutoLaunch_*`, leftovers from a removed Edge.
- Revert: restores the entries.

## File Explorer

### file_explorer_preferences (on)
Shows file extensions and hidden files, and opens on This PC.
- Revert: restores the values.

### classic_context_menu (on)
Restores the full right-click menu, without "Show more options". Takes effect after signing out.
- Revert: removes the key.

### alternative_file_manager (off)
Opens folders in Explorer++ (`choco_package`, `executable_name`), and installs it if missing.
- `explorer.exe` stays, because it also runs the taskbar and desktop.
- Win+E, Control Panel and Recycle Bin still use Explorer.
- Not tested on a real machine yet.
- Revert: restores Explorer as the default for folders.

## Performance

### performance_options (on)
System Properties > Performance Options as a config:
- Custom visual effects: everything off except smooth screen fonts
- `menu_show_delay_ms`: delay before menus open
- `processor_priority_separation`: 2 means "Programs" on the Advanced tab
- Revert: restores the values.

### fast_startup_off (on)
Makes shutdown a real shutdown. Needs a reboot.
- Revert: restores the value.

### game_dvr_off (on)
Turns off Game Bar capture and background recording.
- Revert: restores the values.

## Page file

See [page-file.md](page-file.md) for how these three work together, and why.

### page_file (off)
Sets fixed page files from `files`. Needs a reboot. Warns if Windows is on a temporary page file.
- Revert: returns the page file to Windows-managed.

### page_file_at_startup (off)
Installs the startup task `cx_syscli_page_files`.
- Revert: removes the task.

### page_file_encryption (off)
Encrypts page file contents with a key discarded at each boot. Only checked when elevated.
- Revert: restores the setting.

### bitlocker_off_drives (off)
Decrypts the drives in `drives`. **The files on those drives stop being encrypted.**
- Revert: does not re-encrypt. Use `manage-bde -on E:`.

## Developer machine

### developer_settings (on)
Turns on long file paths and Developer Mode. Needs a reboot.
- Revert: restores the values.

### wsl_limits (off)
Sets four values in `%USERPROFILE%\.wslconfig` and keeps everything else, including your comments:

| Setting | `.wslconfig` key | Means |
|---|---|---|
| `memory` | `memory` | the most RAM the Docker VM can use |
| `localhost_forwarding` | `localhostForwarding` | `false` keeps WSL VMs off Windows' 127.0.0.1 |
| `swap_file` | `swapFile` | where WSL's swap lives |
| `auto_memory_reclaim` | `autoMemoryReclaim` | `dropCache` returns the VM's cache to Windows |

Run `wsl --shutdown` to use new values; this stops Docker for a moment.
- Revert: restores the original file.

### docker_config (off)
Sets the fields under `desktop` in Docker Desktop's `settings-store.json`, and those under `daemon` in `.docker/daemon.json`. Other fields are kept.
- The example settings: Docker AI off, autostart off, the VM on drive D, 20 GB build cache.
- Restart Docker Desktop to use it.
- Revert: restores the original files.
