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
