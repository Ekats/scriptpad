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
- `pgrep` (procps) and `ss` (iproute2), used by the toggle checks
- Optional: `ksshaskpass`, so `sudo` in a script can ask for your password

Build from source:

- `kpackagetool6`, used by `install.sh`
- `zip`, used by `build.sh` to make a `.plasmoid`

## Usage

Click **+** to add a script. A toggle has **Turn on**, **Turn off**, and
**It's on when…** (pick a service, program, port, file, or write your own check).
For example, a Bluetooth toggle:

- Turn on: `sudo systemctl start bluetooth`
- Turn off: `sudo systemctl stop bluetooth`
- It's on when: a service is running, `bluetooth`

**Add state (advanced)** turns a toggle into a chain of three or more states, each
with its own command and status check.

Tips:

- `sudo` asks for your password in a dialog (needs `ksshaskpass`).
- "command not found"? Use the full path, e.g. `~/.local/bin/tool`.
- Commands that wait for input will hang, so pass `--yes`-style flags instead.
  Click a stuck script again to stop it.
- Turn on **Ask before running** for scripts you don't want to run by accident.

## License

AGPL-3.0-or-later
