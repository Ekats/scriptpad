# Scriptpad

![Scriptpad](assets/screenshot.png)

Scriptpad is a Plasma 6 panel widget that lists shell commands in a popup.
Clicking one runs it and shows the exit code and output.

- **Run**: runs a command once. Clicking it while it's running stops it.
- **Toggle**: a switch for something that is on or off, like a service. It shows
  the real current state.
- **Process**: starts a long-running command. Switching it off sends Ctrl+C.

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

Click **+** to add a script.

A toggle has **Turn on**, **Turn off**, and **It's on when**: a service is
running, a program is running, a port is open, a file exists, or your own command
(on when it succeeds). Scriptpad checks it when you open the popup and a few
seconds after you switch. For example, a Bluetooth toggle:

- Turn on: `sudo systemctl start bluetooth`
- Turn off: `sudo systemctl stop bluetooth`
- It's on when: a service is running, `bluetooth`

For more than two states, use **Add state** in the settings. Each state then has
its own command and its own check, and Scriptpad shows the first state whose check
succeeds.

A process keeps running in the background, even with the popup closed, until you
switch it off. Its output appears once it has stopped.

Tips:

- `sudo` asks for your password in a dialog (needs `ksshaskpass`).
- Writing your own check? Test it in a terminal: `mycheck; echo $?` should print
  0 only when it's on.
- "command not found"? Use the full path, e.g. `~/.local/bin/tool`.
- Commands that wait for input will hang, so pass `--yes`-style flags instead.
  Click a stuck script again to stop it.
- Turn on **Ask before running** for scripts you don't want to run by accident.

## License

AGPL-3.0-or-later
