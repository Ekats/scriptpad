# Scriptpad

![Scriptpad](assets/screenshot.png)

Your shell scripts, one click away in the Plasma panel.

Scriptpad is a KDE Plasma 6 widget that keeps a list of commands in a popup.
Click one to run it, and you'll see whether it worked, its exit code and its output.

- **Run**: a button for one-off commands, like updating the system or clearing a cache.
- **Toggle**: a switch for things that are on or off, like a service or a VPN. It
  checks the current state every time you open the popup. Toggles can have more than two states.
- **Process**: a switch for long-running commands, like an emulator or a dev server.
  Switching it off stops the command the same way Ctrl+C does in a terminal.

## Install

**From Plasma:** right-click the panel → *Add or Manage Widgets* → *Get New
Widgets* → *Download New Plasma Widgets*, then search for "Scriptpad".

**From source:**

```
git clone https://github.com/Ekats/scriptpad.git
cd scriptpad
./install.sh
```

Run it as your normal user, not with `sudo`. It restarts the Plasma shell, so your
panel disappears for a moment. Then right-click the panel → *Add or Manage
Widgets*, search for "Scriptpad" and add it.

To make a `.plasmoid` file you can install on another machine (needs `zip`):

```
./build.sh
```

## Requirements

- KDE Plasma 6
- `plasma5support` (most Plasma 6 installs already have it)
- For **Process** scripts: `setsid` (from util-linux) and coreutils 9.0 or newer.
  Current distros have both.
- Optional: `ksshaskpass`, so scripts that use `sudo` can ask for your password

## Adding scripts

Click **+** in the popup, or right-click the widget → *Configure Scriptpad*.
Give the script a name, an icon and a type, then the command. **Browse…** picks
an existing script file.

### Run

The command runs when you click the row. A spinner shows while it runs. When it
finishes you'll see ✓ or ✗, the exit code, the time, and the last lines of its output.
Hover over the output to see all of it.

### Toggle

A toggle is a list of states. Each state has:

- a **command** that switches to that state
- an optional **status check**: a command that succeeds (exit code 0) when that state is active

When you open the popup, Scriptpad runs the status checks, and the first state whose
check succeeds is shown as active. Clicking the row moves to the next state. A
toggle with two states shows as a normal switch. With three or more, each state is a
dot you can click to jump straight to it.

Example: a systemd user service. Replace `myservice` with the service's name.

| State | Command | Status check |
|-------|---------|--------------|
| Off | `systemctl --user stop myservice` | `! systemctl --user is-active --quiet myservice` |
| On | `systemctl --user start myservice` | `systemctl --user is-active --quiet myservice` |

### Process

Switch it on to start the command and it keeps running in the background, even if
you close the popup. Switch it off to stop it with Ctrl+C. Its output appears after
it stops.

If the Plasma shell restarts while a process is running, the process keeps going,
and Scriptpad still shows it as running so you can stop it. Its output from before the
restart is lost, though.

## Tips

- **sudo works.** Commands don't run in a terminal, so Scriptpad lets `sudo` ask
  for your password in a KDE dialog. This needs `ksshaskpass`.
- **"command not found"?** The widget doesn't always have the same `PATH` as your
  terminal. Use the full path, e.g. `~/.local/bin/mytool`.
- **Interactive commands won't work.** Anything that waits for you to type,
  besides `sudo`'s password, will hang. Give it the input with flags (`--yes`, `-y`)
  instead.
- **A process that ignores Ctrl+C** keeps running when you switch it off. Make
  sure your script exits on Ctrl+C.

## Uninstall

Remove the widget from your panel. If you installed from source, also run:

```
./uninstall.sh
```

## License

AGPL-3.0-or-later. See [LICENSE](LICENSE).
