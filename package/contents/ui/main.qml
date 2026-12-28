import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import "utils.js" as Utils

PlasmoidItem {
    id: root

    property int runCounter: 0
    // source string -> { sid, kind: "run" | "status" | "signal" | "alive", stateIndex, gen }
    property var pending: ({})
    // sid -> generation of the latest status sweep; older results are dropped
    property var checkGen: ({})
    // sid -> { left, matches: { stateIndex: bool } } for the sweep in flight
    property var checkAcc: ({})
    // sid -> timestamps (ms) of the follow-up status checks still to run
    property var recheckDue: ({})

    preferredRepresentation: compactRepresentation

    Plasmoid.icon: Plasmoid.configuration.iconName || "system-run"

    toolTipMainText: "Scriptpad"
    toolTipSubText: i18np("%1 script", "%1 scripts", scriptsModel.count)

    ListModel {
        id: scriptsModel
    }

    P5Support.DataSource {
        id: executor
        engine: "executable"
        connectedSources: []

        onNewData: function (sourceName, data) {
            let info = root.pending[sourceName];
            if (!info)
                return;
            disconnectSource(sourceName);
            delete root.pending[sourceName];
            root.handleResult(info, data["exit code"], String(data["stdout"] || ""), String(data["stderr"] || ""));
        }
    }

    function indexOfId(sid) {
        for (let i = 0; i < scriptsModel.count; i++) {
            if (scriptsModel.get(i).sid === sid)
                return i;
        }
        return -1;
    }

    function statesOf(i) {
        try {
            return JSON.parse(scriptsModel.get(i).statesJson);
        } catch (e) {
            return [];
        }
    }

    function exec(cmd, info) {
        let source = Utils.ASKPASS_PREFIX + cmd + " #sb" + (++runCounter);
        pending[source] = info;
        executor.connectSource(source);
    }

    function handleResult(info, exitCode, stdout, stderr) {
        if (info.kind === "status") {
            handleStatus(info, exitCode);
            return;
        }
        if (info.kind === "alive") {
            handleAlive(info, exitCode);
            return;
        }
        let i = indexOfId(info.sid);
        if (i < 0)
            return;
        let now = Qt.formatTime(new Date(), "HH:mm:ss");
        if (info.kind === "signal") {
            // ^C is silent on success; a failure is shown and clears "stopping"
            if (exitCode === 0)
                return;
            scriptsModel.setProperty(i, "stopping", false);
            scriptsModel.setProperty(i, "hasResult", true);
            scriptsModel.setProperty(i, "ok", false);
            scriptsModel.setProperty(i, "stopped", false);
            scriptsModel.setProperty(i, "code", exitCode);
            scriptsModel.setProperty(i, "output", i18n("^C failed: ") + (stdout + stderr).trim());
            scriptsModel.setProperty(i, "time", now);
            if (scriptsModel.get(i).detached)
                checkAlive(i);
            return;
        }
        let wasStopping = scriptsModel.get(i).stopping;
        checkGen[info.sid] = (checkGen[info.sid] || 0) + 1;
        scriptsModel.setProperty(i, "running", false);
        scriptsModel.setProperty(i, "stopping", false);
        scriptsModel.setProperty(i, "detached", false);
        scriptsModel.setProperty(i, "hasResult", true);
        scriptsModel.setProperty(i, "stopped", wasStopping && (exitCode === 130 || exitCode === 0));
        scriptsModel.setProperty(i, "ok", exitCode === 0);
        scriptsModel.setProperty(i, "code", exitCode);
        scriptsModel.setProperty(i, "output", (stdout + stderr).trim());
        scriptsModel.setProperty(i, "time", now);
        if (scriptsModel.get(i).scriptType === "toggle") {
            if (exitCode === 0)
                scriptsModel.setProperty(i, "lastRunIndex", info.stateIndex);
            checkStatus(i);
            scheduleRechecks(info.sid);
        }
    }

    // Slow starts: look again 2 s and 5 s after a switch command finished
    function scheduleRechecks(sid) {
        let now = Date.now();
        recheckDue[sid] = [now + 2000, now + 5000];
        recheckTimer.start();
    }

    function cancelRechecks(sid) {
        delete recheckDue[sid];
    }

    Timer {
        id: recheckTimer
        interval: 250
        repeat: true
        onTriggered: {
            let now = Date.now();
            let more = false;
            for (let sid in root.recheckDue) {
                let left = root.recheckDue[sid].filter(function (t) {
                    return t > now;
                });
                if (left.length === root.recheckDue[sid].length) {
                    more = true;
                    continue;
                }
                if (left.length > 0) {
                    root.recheckDue[sid] = left;
                    more = true;
                } else {
                    delete root.recheckDue[sid];
                }
                let i = root.indexOfId(sid);
                if (i >= 0)
                    root.checkStatus(i, true);
            }
            if (!more)
                stop();
        }
    }

    function handleStatus(info, exitCode) {
        if (checkGen[info.sid] !== info.gen)
            return;
        let i = indexOfId(info.sid);
        if (i < 0)
            return;
        if (scriptsModel.get(i).checkCmd) {
            scriptsModel.setProperty(i, "activeState", exitCode === 0 ? 1 : 0);
            scriptsModel.setProperty(i, "checking", false);
            return;
        }
        let acc = checkAcc[info.sid];
        acc.matches[info.stateIndex] = exitCode === 0;
        if (--acc.left > 0)
            return;
        let found = -1;
        for (let s = 0; s < statesOf(i).length; s++) {
            if (acc.matches[s]) {
                found = s;
                break;
            }
        }
        scriptsModel.setProperty(i, "activeState", found >= 0 ? found : scriptsModel.get(i).lastRunIndex);
        scriptsModel.setProperty(i, "checking", false);
    }

    // Run every state's statusCommand concurrently; the first state (in list
    // order) whose check exits 0 becomes the active one.
    // A simple toggle runs its one "It's on when" check instead. quiet: don't
    // dim the row (follow-up rechecks).
    function checkStatus(i, quiet) {
        let row = scriptsModel.get(i);
        if (row.scriptType !== "toggle")
            return;
        let sid = row.sid;
        let gen = (checkGen[sid] || 0) + 1;
        checkGen[sid] = gen;
        if (row.checkCmd) {
            scriptsModel.setProperty(i, "checking", !quiet);
            exec(row.checkCmd, { sid: sid, kind: "status", stateIndex: 1, gen: gen });
            return;
        }
        let states = statesOf(i);
        let withCheck = [];
        for (let s = 0; s < states.length; s++) {
            if (states[s].statusCommand)
                withCheck.push(s);
        }
        if (withCheck.length === 0) {
            scriptsModel.setProperty(i, "activeState", row.lastRunIndex);
            scriptsModel.setProperty(i, "checking", false);
            return;
        }
        checkAcc[sid] = { left: withCheck.length, matches: {} };
        scriptsModel.setProperty(i, "checking", !quiet);
        for (let k = 0; k < withCheck.length; k++)
            exec(states[withCheck[k]].statusCommand, { sid: sid, kind: "status", stateIndex: withCheck[k], gen: gen });
    }

    // Is a process or run script's group still alive? Only meaningful when no
    // start source is pending, i.e. to find processes that outlived a
    // plasmashell restart (or to confirm that a detached one has stopped).
    function checkAlive(i) {
        let row = scriptsModel.get(i);
        if (row.scriptType === "toggle" || (row.running && !row.detached))
            return;
        let gen = (checkGen[row.sid] || 0) + 1;
        checkGen[row.sid] = gen;
        if (!row.running)
            scriptsModel.setProperty(i, "checking", true);
        exec(Utils.processAliveCommand(row.sid), { sid: row.sid, kind: "alive", gen: gen });
    }

    function handleAlive(info, exitCode) {
        if (checkGen[info.sid] !== info.gen)
            return;
        let i = indexOfId(info.sid);
        if (i < 0)
            return;
        scriptsModel.setProperty(i, "checking", false);
        let row = scriptsModel.get(i);
        if (exitCode === 0) {
            if (!row.running) {
                scriptsModel.setProperty(i, "running", true);
                scriptsModel.setProperty(i, "detached", true);
            }
        } else if (row.running && row.detached) {
            scriptsModel.setProperty(i, "running", false);
            scriptsModel.setProperty(i, "detached", false);
            scriptsModel.setProperty(i, "hasResult", row.stopping);
            scriptsModel.setProperty(i, "stopped", row.stopping);
            scriptsModel.setProperty(i, "ok", false);
            scriptsModel.setProperty(i, "code", -1);
            scriptsModel.setProperty(i, "output", "");
            scriptsModel.setProperty(i, "time", Qt.formatTime(new Date(), "HH:mm:ss"));
            scriptsModel.setProperty(i, "stopping", false);
        }
    }

    function checkAllStatuses() {
        for (let i = 0; i < scriptsModel.count; i++) {
            checkStatus(i);
            checkAlive(i);
        }
    }

    // Detached processes never return a start source, so after ^C look again
    Timer {
        id: aliveRecheck
        property var sids: []
        interval: 1000
        onTriggered: {
            let list = sids;
            sids = [];
            for (let k = 0; k < list.length; k++) {
                let i = root.indexOfId(list[k]);
                if (i >= 0)
                    root.checkAlive(i);
            }
        }
    }

    function interrupt(i) {
        let row = scriptsModel.get(i);
        scriptsModel.setProperty(i, "stopping", true);
        exec(Utils.processStopCommand(row.sid), { sid: row.sid, kind: "signal" });
        if (row.detached) {
            aliveRecheck.sids = aliveRecheck.sids.concat([row.sid]);
            aliveRecheck.restart();
        }
    }

    // stateIndex: toggle state to run; -1 means "next after the active one"
    // (or the first when unknown). Ignored for run scripts.
    function activate(i, stateIndex) {
        let row = scriptsModel.get(i);
        if (row.confirmPending)
            return;
        // Run scripts start like processes so that a stuck one can be stopped
        // with ^C by clicking it again. Stopping is never confirmed.
        if (row.scriptType !== "toggle" && row.running) {
            interrupt(i);
            return;
        }
        if (!startCommand(i, stateIndex))
            return;
        if (row.confirm) {
            scriptsModel.setProperty(i, "confirmPending", true);
            scriptsModel.setProperty(i, "confirmState", stateIndex);
            return;
        }
        doActivate(i, stateIndex);
    }

    function confirmRun(i) {
        let s = scriptsModel.get(i).confirmState;
        cancelConfirm(i);
        doActivate(i, s);
    }

    function cancelConfirm(i) {
        scriptsModel.setProperty(i, "confirmPending", false);
        scriptsModel.setProperty(i, "confirmState", -1);
    }

    // Toggle state that activate(i, stateIndex) switches to
    function targetState(row, count, stateIndex) {
        return stateIndex >= 0 ? stateIndex : (row.activeState < 0 ? 0 : (row.activeState + 1) % count);
    }

    // The command activate() would start, or "" when nothing would run
    function startCommand(i, stateIndex) {
        let row = scriptsModel.get(i);
        if (row.running)
            return "";
        if (row.scriptType !== "toggle")
            return !row.checking ? row.command : "";
        let states = statesOf(i);
        if (states.length === 0)
            return "";
        let s = states[targetState(row, states.length, stateIndex)];
        return s ? s.command : "";
    }

    function doActivate(i, stateIndex) {
        let row = scriptsModel.get(i);
        let cmd = startCommand(i, stateIndex);
        if (!cmd)
            return;
        if (row.scriptType !== "toggle") {
            // Invalidate any liveness check still in flight
            checkGen[row.sid] = (checkGen[row.sid] || 0) + 1;
            scriptsModel.setProperty(i, "running", true);
            scriptsModel.setProperty(i, "stopping", false);
            scriptsModel.setProperty(i, "detached", false);
            scriptsModel.setProperty(i, "stopped", false);
            scriptsModel.setProperty(i, "hasResult", false);
            scriptsModel.setProperty(i, "startedAt", Qt.formatTime(new Date(), "HH:mm:ss"));
            exec(Utils.processStartCommand(row.sid, cmd), { sid: row.sid, kind: "run", stateIndex: -1 });
            return;
        }
        let target = targetState(row, statesOf(i).length, stateIndex);
        cancelRechecks(row.sid);
        scriptsModel.setProperty(i, "running", true);
        scriptsModel.setProperty(i, "runningTarget", target);
        exec(cmd, { sid: row.sid, kind: "run", stateIndex: target });
    }

    function cleanStates(raw) {
        if (!Array.isArray(raw))
            return [];
        return raw.filter(function (s) {
            return s && typeof s === "object";
        }).map(function (s) {
            return { name: String(s.name || ""), command: String(s.command || ""), statusCommand: String(s.statusCommand || "") };
        });
    }

    // Rebuild from config, carrying over runtime state for ids that survive.
    function rebuild() {
        let old = {};
        for (let i = 0; i < scriptsModel.count; i++) {
            let r = scriptsModel.get(i);
            old[r.sid] = {
                running: r.running, runningTarget: r.runningTarget, activeState: r.activeState,
                lastRunIndex: r.lastRunIndex, checking: r.checking, hasResult: r.hasResult,
                ok: r.ok, code: r.code, output: r.output, time: r.time,
                stopping: r.stopping, detached: r.detached, stopped: r.stopped, startedAt: r.startedAt
            };
        }
        let list = Utils.parseScriptList(Plasmoid.configuration.scripts);
        scriptsModel.clear();
        recheckDue = {};
        for (let i = 0; i < list.length; i++) {
            let e = Utils.normalizeToggle(list[i]);
            let isToggle = e.type === "toggle";
            let states = isToggle ? cleanStates(e.states) : [];
            let prev = old[String(e.id !== undefined ? e.id : i + 1)];
            // Edits can shrink the state list under a preserved index
            let clamp = function (n) {
                return n < states.length ? n : -1;
            };
            scriptsModel.append({
                sid: String(e.id !== undefined ? e.id : i + 1),
                name: e.name || "",
                iconName: e.icon || "system-run",
                scriptType: isToggle ? "toggle" : (e.type === "process" ? "process" : "run"),
                command: e.command || "",
                statesJson: JSON.stringify(states),
                checkCmd: Utils.isSimpleToggle(e) ? Utils.checkCommand(e.check) : "",
                running: prev ? prev.running : false,
                runningTarget: prev ? prev.runningTarget : -1,
                activeState: prev ? clamp(prev.activeState) : -1,
                lastRunIndex: prev ? clamp(prev.lastRunIndex) : -1,
                checking: prev ? prev.checking : false,
                hasResult: prev ? prev.hasResult : false,
                ok: prev ? prev.ok : false,
                code: prev ? prev.code : 0,
                output: prev ? prev.output : "",
                time: prev ? prev.time : "",
                stopping: prev ? prev.stopping : false,
                detached: prev ? prev.detached : false,
                stopped: prev ? prev.stopped : false,
                startedAt: prev ? prev.startedAt : "",
                confirm: !!e.confirm,
                confirmPending: false,
                confirmState: -1
            });
        }
        // Commands may have changed, so re-resolve every toggle
        checkAllStatuses();
    }

    Connections {
        target: Plasmoid.configuration
        function onScriptsChanged() {
            root.rebuild();
        }
    }

    onExpandedChanged: function (expanded) {
        if (expanded) {
            checkAllStatuses();
            return;
        }
        for (let i = 0; i < scriptsModel.count; i++)
            cancelConfirm(i);
    }

    Component.onCompleted: rebuild()

    fullRepresentation: ColumnLayout {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 22
        Layout.preferredHeight: Kirigami.Units.gridUnit * 18
        spacing: 0

        PlasmaExtras.PlasmoidHeading {
            Layout.fillWidth: true

            RowLayout {
                anchors.fill: parent

                Kirigami.Heading {
                    Layout.fillWidth: true
                    level: 3
                    text: "Scriptpad"
                }
                PlasmaComponents.ToolButton {
                    icon.name: "list-add"
                    text: i18n("Add or edit scripts")
                    display: PlasmaComponents.AbstractButton.IconOnly
                    onClicked: Plasmoid.internalAction("configure").trigger()

                    PlasmaComponents.ToolTip {
                        text: parent.text
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                anchors.fill: parent
                visible: scriptsModel.count > 0
                clip: true
                model: scriptsModel

                delegate: PlasmaComponents.ItemDelegate {
                    id: delegate

                    required property int index
                    required property string name
                    required property string iconName
                    required property string scriptType
                    required property string statesJson
                    required property bool running
                    required property int runningTarget
                    required property int activeState
                    required property bool checking
                    required property bool hasResult
                    required property bool ok
                    required property int code
                    required property string output
                    required property string time
                    required property bool stopping
                    required property bool detached
                    required property bool stopped
                    required property string startedAt
                    required property bool confirmPending
                    required property int confirmState

                    readonly property var stateList: JSON.parse(statesJson)
                    readonly property string confirmText: {
                        if (!isToggle)
                            return i18n("Run “%1”?", name);
                        let n = stateList.length;
                        let t = confirmState >= 0 ? confirmState : (activeState < 0 ? 0 : (activeState + 1) % Math.max(n, 1));
                        return i18n("Switch “%1” to %2?", name, stateList[t] ? stateList[t].name : "");
                    }
                    readonly property bool isToggle: scriptType === "toggle"
                    readonly property bool isSwitch: isToggle && stateList.length === 2
                    readonly property bool isProcess: scriptType === "process"
                    readonly property string statusText: {
                        if (running) {
                            if (detached)
                                return i18n("Running (started before restart, output unavailable)");
                            if (stopping)
                                return i18n("Stopping…");
                            if (!isProcess)
                                return isToggle ? i18n("Running…") : i18n("Running… click to stop");
                            return i18n("Running since %1", startedAt);
                        }
                        if (stopped)
                            return "■ " + i18n("stopped") + (code >= 0 ? " · exit " + code : "") + " · " + time;
                        return (ok ? "✓" : "✗") + " exit " + code + " · " + time;
                    }

                    width: ListView.view.width
                    onClicked: root.activate(index, -1)

                    contentItem: RowLayout {
                        spacing: Kirigami.Units.smallSpacing

                        Item {
                            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                            Layout.preferredHeight: Kirigami.Units.iconSizes.medium

                            Kirigami.Icon {
                                anchors.fill: parent
                                visible: delegate.isToggle || delegate.isProcess || !delegate.running
                                source: delegate.iconName
                            }
                            PlasmaComponents.BusyIndicator {
                                anchors.fill: parent
                                visible: !delegate.isToggle && !delegate.isProcess && delegate.running
                                running: visible
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            PlasmaComponents.Label {
                                Layout.fillWidth: true
                                text: delegate.name
                                elide: Text.ElideRight
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                visible: delegate.confirmPending
                                spacing: Kirigami.Units.smallSpacing

                                PlasmaComponents.Label {
                                    Layout.fillWidth: true
                                    text: delegate.confirmText
                                    elide: Text.ElideRight
                                }
                                PlasmaComponents.Button {
                                    icon.name: "media-playback-start"
                                    text: i18n("Run")
                                    onClicked: root.confirmRun(delegate.index)
                                }
                                PlasmaComponents.Button {
                                    text: i18n("Cancel")
                                    onClicked: root.cancelConfirm(delegate.index)
                                }
                            }
                            PlasmaComponents.Label {
                                Layout.fillWidth: true
                                visible: !delegate.confirmPending && (delegate.running || delegate.hasResult)
                                font: Kirigami.Theme.smallFont
                                elide: Text.ElideRight
                                color: delegate.running ? Kirigami.Theme.textColor : (delegate.stopped ? Kirigami.Theme.disabledTextColor : (delegate.ok ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.negativeTextColor))
                                text: delegate.statusText
                            }
                            PlasmaComponents.Label {
                                Layout.fillWidth: true
                                // Process rows can show a failed ^C while still running
                                visible: !delegate.confirmPending && (!delegate.running || delegate.isProcess) && delegate.hasResult && delegate.output !== ""
                                text: delegate.isToggle ? delegate.output : Utils.tailLines(delegate.output, 4)
                                font.family: Kirigami.Theme.fixedWidthFont.family
                                font.pointSize: Kirigami.Theme.smallFont.pointSize * 0.9
                                wrapMode: Text.WrapAnywhere
                                maximumLineCount: 4
                                elide: Text.ElideRight

                                HoverHandler {
                                    id: outputHover
                                }
                                PlasmaComponents.ToolTip {
                                    visible: outputHover.hovered
                                    text: delegate.output
                                }
                            }
                        }

                        // Two-state toggle: plain switch with the current state's name
                        RowLayout {
                            visible: delegate.isSwitch
                            spacing: Kirigami.Units.smallSpacing
                            opacity: delegate.checking ? 0.5 : 1

                            PlasmaComponents.Label {
                                visible: delegate.activeState >= 0
                                text: delegate.activeState >= 0 ? delegate.stateList[delegate.activeState].name : ""
                                font: Kirigami.Theme.smallFont
                            }
                            PlasmaComponents.Switch {
                                checked: delegate.activeState === 1
                                enabled: !delegate.running && delegate.activeState >= 0 && !delegate.confirmPending
                                onToggled: {
                                    root.activate(delegate.index, -1);
                                    checked = Qt.binding(function () {
                                        return delegate.activeState === 1;
                                    });
                                }
                            }
                        }

                        // Process: switch is on while running; flipping it sends ^C
                        RowLayout {
                            visible: delegate.isProcess
                            spacing: Kirigami.Units.smallSpacing
                            opacity: delegate.checking ? 0.5 : 1

                            PlasmaComponents.Label {
                                text: delegate.stopping ? i18n("Stopping…") : (delegate.running ? i18n("Running") : i18n("Stopped"))
                                font: Kirigami.Theme.smallFont
                            }
                            PlasmaComponents.Switch {
                                checked: delegate.running
                                enabled: !delegate.checking && !delegate.confirmPending
                                onToggled: {
                                    root.activate(delegate.index, -1);
                                    checked = Qt.binding(function () {
                                        return delegate.running;
                                    });
                                }
                            }
                        }

                        // Three or more states: chain of state nodes
                        RowLayout {
                            visible: delegate.isToggle && !delegate.isSwitch
                            spacing: 0
                            opacity: delegate.checking ? 0.5 : 1

                            Repeater {
                                model: delegate.stateList

                                Item {
                                    id: node

                                    required property var modelData
                                    required property int index

                                    readonly property bool active: delegate.activeState === index
                                    readonly property int dot: Kirigami.Units.iconSizes.small

                                    implicitWidth: nodeRow.implicitWidth
                                    implicitHeight: nodeRow.implicitHeight

                                    RowLayout {
                                    id: nodeRow
                                    anchors.fill: parent
                                    spacing: 0

                                    // Connector to the previous node, aligned with the dots
                                    Rectangle {
                                        visible: node.index > 0
                                        Layout.alignment: Qt.AlignTop
                                        Layout.topMargin: (node.dot - height) / 2
                                        Layout.preferredWidth: Kirigami.Units.smallSpacing * 2
                                        Layout.preferredHeight: 2
                                        color: Kirigami.Theme.highlightColor
                                        opacity: 0.5
                                    }

                                    ColumnLayout {
                                        spacing: 0

                                        Rectangle {
                                            Layout.alignment: Qt.AlignHCenter
                                            Layout.preferredWidth: node.dot
                                            Layout.preferredHeight: node.dot
                                            radius: width / 2
                                            color: node.active ? Kirigami.Theme.highlightColor : "transparent"
                                            border.width: 2
                                            border.color: Kirigami.Theme.highlightColor

                                            PlasmaComponents.BusyIndicator {
                                                anchors.fill: parent
                                                visible: delegate.running && delegate.runningTarget === node.index
                                                running: visible
                                            }
                                        }
                                        PlasmaComponents.Label {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: node.modelData.name
                                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                                            font.bold: node.active
                                        }
                                    }

                                    }

                                    // Clicking a node runs that state directly
                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: !delegate.running && !delegate.confirmPending
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.activate(delegate.index, node.index)
                                    }
                                }
                            }
                        }

                        Kirigami.Icon {
                            visible: !delegate.isToggle && !delegate.isProcess
                            Layout.preferredWidth: Kirigami.Units.iconSizes.small
                            Layout.preferredHeight: Kirigami.Units.iconSizes.small
                            source: delegate.running ? "media-playback-stop" : "media-playback-start"
                        }
                    }
                }
            }

            PlasmaExtras.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 4
                visible: scriptsModel.count === 0
                text: i18n("No scripts")
                iconName: "system-run"
                // internalAction() is a QAction, which helpfulAction can't take
                helpfulAction: Kirigami.Action {
                    icon.name: "list-add"
                    text: i18n("Add script…")
                    onTriggered: Plasmoid.internalAction("configure").trigger()
                }
            }
        }
    }
}
