# Scriptpad

![Scriptpad](assets/screenshot.png)

KDE Plasma 6 plasmoid that lists your shell scripts in a popup. Each entry is
a one-shot **run** button, a **toggle** switch backed by a status command, or a
long-running **process** that a switch starts and stops with ^C. Pure QML, no
C++ plugin.

## Dependencies

### Runtime

- KDE Plasma 6 (6.0+)
- `plasma5support` (provides the `executable` data engine used to run commands)
- `kpackagetool6` (to install)
- For **process** scripts: `setsid` (util-linux) and coreutils 9.0+ (for
  `env --default-signal`)
- Optional: `ksshaskpass`, so `sudo` in a script can ask for a password

### Build

- `zip`, only for `build.sh` (making a `.plasmoid`); `install.sh` needs nothing
  beyond `kpackagetool6`

## Install

```
./install.sh
```

This installs (or upgrades) the plasmoid and restarts plasmashell. Then add
"Scriptpad" from the widget picker. Run it as your normal user, not with sudo.

## Build a .plasmoid

```
./build.sh
```

Writes `scriptpad-<version>.plasmoid`, the file to upload to the KDE Store or
install with `kpackagetool6 -t Plasma/Applet -i scriptpad-<version>.plasmoid`.

## Uninstall

```
./uninstall.sh
```

## Script configuration

Open the widget settings (or the "+" button in the popup). Fields per script:

| Field | Applies to | Meaning |
|-------|-----------|---------|
| Name, Icon | all | Row label and icon |
| Type | all | `Run`, `Toggle` or `Process` |
| Command | run, process | Shell command; "Browse…" inserts a script path |
| States | toggle | Two or more nodes, each with a name, a command that switches to it, and an optional status check (exit 0 = this state is active) |

A toggle's current state is the first state whose status check exits 0; clicking
the row runs the next state, clicking a node runs that state directly.

A process runs in its own process group (`setsid`) with its group id in
`$XDG_RUNTIME_DIR/scriptpad/<id>.pid`. Switching it off sends SIGINT (^C) to
the whole group; there is no escalation to SIGKILL, so a process that ignores
^C keeps running. A process that outlived a plasmashell restart is detected
through the pidfile and shown as running (its output is no longer available).

Commands run without a terminal. So that `sudo` can still ask for a password,
Scriptpad sets `SUDO_ASKPASS` to `ksshaskpass` (KDE's password dialog) when it is
installed and you haven't set `SUDO_ASKPASS` yourself.

Scripts are stored as JSON in the `scripts` config key. The widget starts
empty; use "+" to add your first script.

### Example: toggle a systemd user service

| State | Command | Status check |
|-------|---------|--------------|
| Off | `systemctl --user stop myservice` | `! systemctl --user is-active --quiet myservice` |
| On | `systemctl --user start myservice` | `systemctl --user is-active --quiet myservice` |

## License

AGPL-3.0-or-later. See [LICENSE](LICENSE).
