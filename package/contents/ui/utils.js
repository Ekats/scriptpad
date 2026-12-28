function parseScriptList(raw) {
    if (!raw) return []
    try {
        let parsed = JSON.parse(raw)
        if (!Array.isArray(parsed)) return []
        return parsed.filter(function(entry) {
            return entry && typeof entry === "object"
        })
    } catch (e) {
        console.warn("Scriptpad: corrupted scripts config, resetting:", e)
        return []
    }
}

// Commands run without a terminal, so sudo cannot prompt; with SUDO_ASKPASS set
// it asks through KDE's password dialog instead. A user's own value wins.
var ASKPASS_PREFIX = '[ -z "$SUDO_ASKPASS" ] && command -v ksshaskpass >/dev/null 2>&1'
    + ' && export SUDO_ASKPASS="$(command -v ksshaskpass)"\n'

function shellQuote(s) {
    return "'" + s.replace(/'/g, "'\\''") + "'"
}

// Shell command for a simple toggle's "It's on when…" check (exit 0 = on),
// or "" when the check is empty or invalid.
function checkCommand(check) {
    if (!check || typeof check.value !== "string" || check.value.trim() === "")
        return ""
    let value = check.value.trim()
    switch (check.kind) {
    case "service":
        return "systemctl " + (check.user ? "--user " : "") + "is-active --quiet " + shellQuote(value)
    case "program":
        // The kernel truncates process names to 15 characters, and pgrep -x
        // with a longer pattern never matches
        return "pgrep -x " + shellQuote(value.slice(0, 15))
    case "port":
        return /^\d{1,5}$/.test(value) ? "ss -Hltn 'sport = :" + value + "' | grep -q ." : ""
    case "file":
        if (value.indexOf("~/") === 0) {
            let rest = value.slice(2)
            return rest === "" ? "" : 'test -e "$HOME"/' + shellQuote(rest)
        }
        return "test -e " + shellQuote(value)
    case "custom":
        return check.value
    }
    return ""
}

// Best-guess check for a "Turn on" command, or null
function inferCheck(onCommand) {
    let cmd = String(onCommand || "")
    let m = /^\s*(sudo\s+)?systemctl\s+(--user\s+)?(start|restart)\s+([\w@.:-]+)\s*$/.exec(cmd)
    if (m)
        return { kind: "service", value: m[4].replace(/\.service$/, ""), user: !!m[2] }
    cmd = cmd.trim().replace(/\s*&$/, "")
    if (cmd === "" || /[&|;\n]/.test(cmd))
        return null
    let word = cmd.split(/\s+/)[0]
    if (/^(sudo|cd|env|sh|bash)$/.test(word) || word.indexOf("=") >= 0)
        return null
    let name = word.split("/").pop()
    return name ? { kind: "program", value: name, user: false } : null
}

// True when check is empty, or is what inferCheck produced (so not user-set)
function isAutoCheck(check, inferred) {
    if (!check || !check.value)
        return !check || !check.kind || check.kind === "custom"
    return !!inferred && check.kind === inferred.kind && check.value === inferred.value
        && !!check.user === !!inferred.user
}

// Turns an existing check command back into a guided check where it is one
// of the generated forms, so migrated toggles show up as e.g. "a service is
// running" instead of a custom command
function checkFromCommand(cmd) {
    let m = /^systemctl\s+(--user\s+)?is-active\s+--quiet\s+([\w@.:-]+)$/.exec(cmd)
    if (m)
        return { kind: "service", value: m[2].replace(/\.service$/, ""), user: !!m[1] }
    m = /^pgrep\s+-x\s+([\w.+-]+)$/.exec(cmd)
    if (m)
        return { kind: "program", value: m[1], user: false }
    return { kind: "custom", value: cmd, user: false }
}

// Array.isArray is false for lists that reach QML delegates through
// modelData (they arrive as converted sequences), so check the shape instead
function isList(x) {
    return !!x && typeof x === "object" && typeof x.length === "number"
}

// A simple toggle: exactly two states (Off, On) and a toggle-level check
function isSimpleToggle(entry) {
    return !!entry && entry.type === "toggle" && isList(entry.states)
        && entry.states.length === 2 && !!entry.check && typeof entry.check === "object"
}

// Upgrades old two-state toggles to the simple form where that loses nothing.
// Mutates and returns entry.
function normalizeToggle(entry) {
    if (!entry || entry.type !== "toggle" || !isList(entry.states) || entry.states.length !== 2)
        return entry
    let off = entry.states[0] || {}, on = entry.states[1] || {}
    let offStatus = String(off.statusCommand || ""), onStatus = String(on.statusCommand || "")
    if (!entry.check) {
        if (onStatus.trim() !== "" && offStatus.trim() === "! " + onStatus.trim())
            entry.check = checkFromCommand(onStatus.trim())
        else if (offStatus.trim() === "" && onStatus.trim() === "")
            entry.check = inferCheck(on.command) || { kind: "custom", value: "", user: false }
        else
            return entry
    }
    entry.states = [
        { name: "Off", command: String(off.command || "") },
        { name: "On", command: String(on.command || "") }
    ]
    return entry
}

// Shell expression (double-quoted) for a process script's pidfile
function pidFile(id) {
    return '"' + RUN_DIR + '/' + safeId(id) + '.pid"'
}

var RUN_DIR = '${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/scriptpad'

function safeId(id) {
    return String(id).replace(/[^\w.-]/g, "_")
}

// Runs command in its own process group (so ^C reaches the whole tree) and
// records the group id in the pidfile. SIGINT is reset to default because it
// may otherwise be inherited as ignored.
function processStartCommand(id, command) {
    return 'D="' + RUN_DIR + '"; mkdir -p "$D"; P="$D/' + safeId(id) + '.pid"'
        + '; setsid --wait env --default-signal=INT sh -c \'echo $$ > "$0"; exec sh -c "$1"\' "$P" ' + shellQuote(command)
        + '; rc=$?; rm -f "$P"; exit $rc'
}

// With an empty pidfile `kill -- -""` exits 0 under sh (bash in POSIX mode), so
// the pid must be checked explicitly.
function processStopCommand(id) {
    return 'p=$(cat ' + pidFile(id) + ') && [ -n "$p" ] && kill -INT -- -"$p"'
}

function processAliveCommand(id) {
    return 'p=$(cat ' + pidFile(id) + ' 2>/dev/null) && [ -n "$p" ] && kill -0 -- -"$p" 2>/dev/null'
}

function tailLines(text, n) {
    let lines = text.split("\n")
    return lines.length > n ? lines.slice(-n).join("\n") : text
}
