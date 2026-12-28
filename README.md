# Scriptpad

![Scriptpad](assets/screenshot.png)

A KDE Plasma 6 widget that keeps your scripts one click away in the panel. You see
whether each one worked, its exit code and its output.

- **Run**: a button for one-off commands
- **Toggle**: a switch for things that are on or off (a service, a VPN), with
  their current state shown. It can have more than two states.
- **Process**: a switch that starts a long-running command, and stops it with Ctrl+C

## Install

From Plasma: *Add or Manage Widgets* → *Get New Widgets* → search "Scriptpad".

From source (as your normal user, not with sudo):

```
git clone https://github.com/Ekats/scriptpad.git && cd scriptpad && ./install.sh
```

## Dependencies

Runtime:

- KDE Plasma 6 with `plasma5support`
- `setsid` (util-linux) and coreutils 9+, for run and process scripts
- Optional: `ksshaskpass`, so `sudo` in a script can ask for your password

Build from source:

- `kpackagetool6`, used by `install.sh`
- `zip`, used by `build.sh` to make a `.plasmoid`

## Usage

Click **+** to add a script. A toggle's states each have a command and an optional
status check, a command that succeeds when that state is active. For example:

| State | Command | Status check |
|-------|---------|--------------|
| Off | `systemctl --user stop myservice` | `! systemctl --user is-active --quiet myservice` |
| On | `systemctl --user start myservice` | `systemctl --user is-active --quiet myservice` |

Tips:

- `sudo` asks for your password in a dialog (needs `ksshaskpass`).
- "command not found"? Use the full path, e.g. `~/.local/bin/tool`.
- Commands that wait for input will hang, so pass `--yes`-style flags instead.
  Click a stuck script again to stop it.
- Turn on **Ask before running** for scripts you don't want to run by accident.

## License

AGPL-3.0-or-later
