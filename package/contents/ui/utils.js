function parseScriptList(raw) {
    if (!raw) return []
    try {
        let parsed = JSON.parse(raw)
        if (!Array.isArray(parsed)) return []
        return parsed.filter(function(entry) {
            return entry && typeof entry === "object"
        })
    } catch (e) {
        console.warn("Scriptbar: corrupted scripts config, resetting:", e)
        return []
    }
}

function defaultScripts() {
    return [
        {
            id: "1",
            name: "Sunshine",
            icon: "video-display",
            type: "toggle",
            states: [
                {
                    name: "Off",
                    command: "systemctl --user stop app-dev.lizardbyte.app.Sunshine",
                    statusCommand: "! systemctl --user is-active --quiet app-dev.lizardbyte.app.Sunshine"
                },
                {
                    name: "On",
                    command: "systemctl --user start app-dev.lizardbyte.app.Sunshine",
                    statusCommand: "systemctl --user is-active --quiet app-dev.lizardbyte.app.Sunshine"
                }
            ]
        }
    ]
}

// An unset config means "first run" and gets the default entry; an explicit
// "[]" is a user who deleted everything and must stay empty.
function loadScripts(raw) {
    return raw ? parseScriptList(raw) : defaultScripts()
}
