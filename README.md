# Scriptbar

KDE Plasma 6 plasmoid that lists your shell scripts in a popup. Each entry is
either a one-shot **run** button or a **toggle** switch backed by a status
command. Pure QML, no C++ plugin.

## Dependencies

- KDE Plasma 6 (6.0+)
- `plasma5support` (provides the `executable` data engine used to run commands)
- `kpackagetool6` (to install)

## Install

```
./install.sh
```

This installs (or upgrades) the plasmoid and restarts plasmashell. Then add
"Scriptbar" from the widget picker. Run it as your normal user, not with sudo.

## Uninstall

```
./uninstall.sh
```

## Script configuration

Open the widget settings (or the "+" button in the popup). Fields per script:

| Field | Applies to | Meaning |
|-------|-----------|---------|
| Name, Icon | all | Row label and icon |
| Type | all | `Run` or `Toggle` |
| Command | run | Shell command; "Browse…" inserts a script path |
| States | toggle | Two or more nodes, each with a name, a command that switches to it, and an optional status check (exit 0 = this state is active) |

A toggle's current state is the first state whose status check exits 0; clicking
the row runs the next state, clicking a node runs that state directly.

Scripts are stored as JSON in the `scripts` config key. With no config yet, a
Sunshine (systemd user service) Off/On toggle is provided as an example.
