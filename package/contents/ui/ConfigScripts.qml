import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.iconthemes as KIconThemes
import "utils.js" as Utils

KCM.SimpleKCM {
    id: configRoot

    property string cfg_scripts

    property var scriptList: []

    Component.onCompleted: {
        // Normalize before assigning: the Repeater reads scriptList once, and
        // in-place edits afterwards never reach the cards.
        let list = Utils.parseScriptList(cfg_scripts);
        let before = JSON.stringify(list);
        // Entries without ids cannot keep runtime state across edits.
        for (let i = 0; i < list.length; i++) {
            if (!list[i].id)
                list[i].id = nextId(list);
            Utils.normalizeToggle(list[i]);
        }
        scriptList = list;
        if (JSON.stringify(list) !== before)
            saveList();
    }

    readonly property var checkKinds: ["service", "program", "port", "file", "custom"]
    readonly property var checkKindNames: [i18n("a service is running"), i18n("a program is running"), i18n("a port is open"), i18n("a file exists"), i18n("custom command")]
    readonly property var checkLabels: [i18n("Service name:"), i18n("Program name:"), i18n("Port:"), i18n("File:"), i18n("Command that succeeds when it's on:")]
    readonly property var checkPlaceholders: [i18n("e.g. bluetooth"), i18n("e.g. firefox"), i18n("e.g. 8000"), i18n("e.g. ~/.vpn-up"), i18n("e.g. ping -c1 -W1 10.0.0.1")]

    function browse(field, apply) {
        fileDialog.targetField = field;
        fileDialog.targetApply = apply;
        fileDialog.open();
    }

    // Set a simple toggle's Turn on command. Pre-fills the check when it is
    // empty or still the earlier guess; returns true when the check changed.
    function setOnCommand(index, text) {
        let entry = scriptList[index];
        let on = entry.states[1];
        let wasAuto = Utils.isAutoCheck(entry.check, Utils.inferCheck(on.command));
        on.command = text;
        if (!wasAuto)
            return false;
        entry.check = Utils.inferCheck(text) || { kind: "custom", value: "", user: false };
        return true;
    }

    // Simple toggle -> three states, keeping what the check meant
    function toAdvanced(index) {
        let list = scriptList.slice();
        let entry = list[index];
        let cmd = Utils.checkCommand(entry.check);
        entry.states = [
            { name: "Off", command: entry.states[0].command || "", statusCommand: cmd ? "! " + cmd : "" },
            { name: "On", command: entry.states[1].command || "", statusCommand: cmd },
            { name: "State 3", command: "", statusCommand: "" }
        ];
        delete entry.check;
        commitList(list);
    }

    function saveList() {
        cfg_scripts = JSON.stringify(scriptList);
    }

    // Replace the list so the Repeater rebuilds its delegates.
    function commitList(list) {
        scriptList = list;
        saveList();
    }

    function nextId(list) {
        list = list || scriptList;
        let max = 0;
        for (let i = 0; i < list.length; i++) {
            let n = parseInt(list[i].id, 10);
            if (!isNaN(n) && n > max)
                max = n;
        }
        return String(max + 1);
    }

    function nextName() {
        let taken = {};
        for (let i = 0; i < scriptList.length; i++)
            taken[scriptList[i].name] = true;
        let n = scriptList.length + 1;
        while (taken["Script " + n])
            n++;
        return "Script " + n;
    }

    function move(index, delta) {
        let list = scriptList.slice();
        let target = index + delta;
        if (target < 0 || target >= list.length)
            return;
        let item = list.splice(index, 1)[0];
        list.splice(target, 0, item);
        commitList(list);
    }

    function setType(index, type) {
        let list = scriptList.slice();
        let entry = list[index];
        if (type === "toggle" && entry.type !== "toggle") {
            let on = entry.command || "";
            entry.states = [
                { name: "Off", command: "" },
                { name: "On", command: on }
            ];
            entry.check = Utils.inferCheck(on) || { kind: "custom", value: "", user: false };
            delete entry.command;
        } else if (type !== "toggle" && entry.type === "toggle") {
            let s = entry.states || [];
            let src = Utils.isSimpleToggle(entry) ? s[1] : s[0];
            entry.command = (src && src.command) || "";
            delete entry.states;
            delete entry.check;
        }
        entry.type = type;
        commitList(list);
    }

    // Edit a toggle's state array via fn(states) and rebuild the page.
    function mutateStates(index, fn) {
        let list = scriptList.slice();
        let states = (list[index].states || []).slice();
        fn(states);
        list[index].states = states;
        Utils.normalizeToggle(list[index]);
        commitList(list);
    }

    function moveState(index, s, delta) {
        mutateStates(index, function (states) {
            let target = s + delta;
            if (target < 0 || target >= states.length)
                return;
            let item = states.splice(s, 1)[0];
            states.splice(target, 0, item);
        });
    }

    function shellQuote(path) {
        return /[^\w@%+=:,.\/-]/.test(path) ? "'" + path.replace(/'/g, "'\\''") + "'" : path;
    }

    FileDialog {
        id: fileDialog
        title: i18n("Select script")
        fileMode: FileDialog.OpenFile
        // Text field that receives the path, and what to do with its new text
        property var targetField: null
        property var targetApply: null

        onAccepted: {
            if (selectedFile.toString().indexOf("file://") !== 0 || !targetField)
                return;
            let path = decodeURIComponent(selectedFile.toString().substring(7));
            targetField.insert(targetField.cursorPosition, configRoot.shellQuote(path));
            targetApply(targetField.text);
            configRoot.saveList();
        }
    }

    KIconThemes.IconDialog {
        id: iconDialog
        property int currentIndex: -1
        onIconNameChanged: function (iconName) {
            if (currentIndex >= 0 && iconName) {
                let list = configRoot.scriptList.slice();
                list[currentIndex].icon = iconName;
                configRoot.commitList(list);
            }
        }
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.largeSpacing

        Kirigami.Heading {
            text: i18n("Scripts")
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Repeater {
                model: configRoot.scriptList

                Kirigami.AbstractCard {
                    id: card

                    required property var modelData
                    required property int index

                    readonly property bool isToggle: modelData.type === "toggle"
                    readonly property bool isSimple: Utils.isSimpleToggle(modelData)
                    readonly property bool isAdvanced: isToggle && !isSimple

                    // Simple toggle's "It's on when…" check, mirrored for the UI
                    property string checkKind: (modelData.check && modelData.check.kind) || "custom"
                    property string checkValue: (modelData.check && modelData.check.value) || ""
                    property bool checkUser: !!(modelData.check && modelData.check.user)
                    readonly property int kindIndex: Math.max(0, configRoot.checkKinds.indexOf(checkKind))
                    readonly property string checkCmd: Utils.checkCommand({ kind: checkKind, value: checkValue, user: checkUser })

                    function setCheck(kind, value, user) {
                        checkKind = kind;
                        checkValue = value;
                        checkUser = user;
                        configRoot.scriptList[index].check = { kind: kind, value: value, user: user };
                        configRoot.saveList();
                    }

                    function syncCheck() {
                        let c = configRoot.scriptList[index].check;
                        checkKind = c.kind;
                        checkValue = c.value;
                        checkUser = !!c.user;
                    }

                    Layout.fillWidth: true

                    contentItem: RowLayout {
                        spacing: Kirigami.Units.smallSpacing

                        Kirigami.Icon {
                            Layout.alignment: Qt.AlignTop
                            Layout.preferredWidth: Kirigami.Units.iconSizes.small
                            Layout.preferredHeight: Kirigami.Units.iconSizes.small
                            source: card.modelData.icon || "system-run"
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            QQC2.Label {
                                text: i18n("Name:")
                            }
                            QQC2.TextField {
                                Layout.fillWidth: true
                                text: card.modelData.name || ""
                                placeholderText: i18n("Script 1")
                                onTextEdited: {
                                    configRoot.scriptList[card.index].name = text;
                                    configRoot.saveList();
                                }
                            }

                            QQC2.Label {
                                text: i18n("Icon:")
                            }
                            QQC2.Button {
                                icon.name: card.modelData.icon || "system-run"
                                text: card.modelData.icon || "system-run"
                                onClicked: {
                                    iconDialog.currentIndex = card.index;
                                    iconDialog.open();
                                }
                            }

                            QQC2.Label {
                                text: i18n("Type:")
                            }
                            QQC2.ComboBox {
                                model: [i18n("Run"), i18n("Toggle"), i18n("Process")]
                                currentIndex: card.isToggle ? 1 : (card.modelData.type === "process" ? 2 : 0)
                                onActivated: function (i) {
                                    configRoot.setType(card.index, ["run", "toggle", "process"][i]);
                                }
                            }

                            QQC2.CheckBox {
                                text: i18n("Ask before running")
                                checked: !!card.modelData.confirm
                                onToggled: {
                                    configRoot.scriptList[card.index].confirm = checked;
                                    configRoot.saveList();
                                }
                            }

                            // Run / Process
                            QQC2.Label {
                                visible: !card.isToggle
                                text: i18n("Command:")
                            }
                            CommandRow {
                                visible: !card.isToggle
                                text: card.modelData.command || ""
                                placeholder: i18n("e.g. ~/bin/backup.sh --quick")
                                onEdited: function (t) {
                                    configRoot.scriptList[card.index].command = t;
                                    configRoot.saveList();
                                }
                                onBrowseRequested: function (field) {
                                    configRoot.browse(field, function (t) {
                                        configRoot.scriptList[card.index].command = t;
                                    });
                                }
                            }

                            // Simple toggle
                            ColumnLayout {
                                visible: card.isSimple
                                Layout.fillWidth: true
                                spacing: 0

                                QQC2.Label {
                                    text: i18n("Turn on:")
                                }
                                CommandRow {
                                    text: card.isSimple ? (card.modelData.states[1].command || "") : ""
                                    placeholder: i18n("e.g. sudo systemctl start bluetooth")
                                    onEdited: function (t) {
                                        if (configRoot.setOnCommand(card.index, t))
                                            card.syncCheck();
                                        configRoot.saveList();
                                    }
                                    onBrowseRequested: function (field) {
                                        configRoot.browse(field, function (t) {
                                            if (configRoot.setOnCommand(card.index, t))
                                                card.syncCheck();
                                        });
                                    }
                                }

                                QQC2.Label {
                                    text: i18n("Turn off:")
                                }
                                CommandRow {
                                    text: card.isSimple ? (card.modelData.states[0].command || "") : ""
                                    placeholder: i18n("e.g. sudo systemctl stop bluetooth")
                                    onEdited: function (t) {
                                        configRoot.scriptList[card.index].states[0].command = t;
                                        configRoot.saveList();
                                    }
                                    onBrowseRequested: function (field) {
                                        configRoot.browse(field, function (t) {
                                            configRoot.scriptList[card.index].states[0].command = t;
                                        });
                                    }
                                }

                                QQC2.Label {
                                    text: i18n("It's on when:")
                                }
                                QQC2.ComboBox {
                                    model: configRoot.checkKindNames
                                    currentIndex: card.kindIndex
                                    onActivated: function (i) {
                                        let kind = configRoot.checkKinds[i];
                                        card.setCheck(kind, "", kind === "service" && card.checkUser);
                                        currentIndex = Qt.binding(function () {
                                            return card.kindIndex;
                                        });
                                    }
                                }
                                QQC2.Label {
                                    text: configRoot.checkLabels[card.kindIndex]
                                }
                                QQC2.TextField {
                                    visible: card.checkKind !== "custom"
                                    Layout.fillWidth: true
                                    text: card.checkValue
                                    placeholderText: configRoot.checkPlaceholders[card.kindIndex]
                                    onTextEdited: card.setCheck(card.checkKind, text, card.checkUser)
                                }
                                QQC2.CheckBox {
                                    visible: card.checkKind === "service"
                                    text: i18n("User service (systemctl --user)")
                                    checked: card.checkUser
                                    onToggled: card.setCheck(card.checkKind, card.checkValue, checked)
                                }
                                CommandRow {
                                    visible: card.checkKind === "custom"
                                    browse: false
                                    text: card.checkValue
                                    placeholder: configRoot.checkPlaceholders[4]
                                    onEdited: function (t) {
                                        card.setCheck("custom", t, false);
                                    }
                                }
                                QQC2.Label {
                                    Layout.fillWidth: true
                                    wrapMode: Text.Wrap
                                    font: Kirigami.Theme.smallFont
                                    color: Kirigami.Theme.disabledTextColor
                                    text: card.checkCmd ? i18n("Runs: %1", card.checkCmd) : i18n("Not checked: the switch shows the last state you picked")
                                }

                                QQC2.Button {
                                    Layout.alignment: Qt.AlignLeft
                                    text: i18n("Add state (advanced)")
                                    icon.name: "list-add"
                                    onClicked: configRoot.toAdvanced(card.index)
                                }
                            }

                            // Advanced toggle: chain of states
                            QQC2.Label {
                                visible: card.isAdvanced
                                text: i18n("States:")
                            }
                            ColumnLayout {
                                visible: card.isAdvanced
                                Layout.fillWidth: true
                                spacing: 0

                                Repeater {
                                    model: card.isAdvanced ? (card.modelData.states || []) : []

                                    RowLayout {
                                        id: st

                                        required property var modelData
                                        required property int index

                                        readonly property int count: card.modelData.states.length

                                        Layout.fillWidth: true
                                        spacing: Kirigami.Units.smallSpacing

                                        // Dot with a connector running down to the next state
                                        Item {
                                            Layout.fillHeight: true
                                            Layout.preferredWidth: Kirigami.Units.iconSizes.small

                                            Rectangle {
                                                id: dot
                                                anchors.top: parent.top
                                                anchors.topMargin: Kirigami.Units.smallSpacing
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                width: Kirigami.Units.iconSizes.small
                                                height: width
                                                radius: width / 2
                                                color: Kirigami.Theme.highlightColor
                                            }
                                            Rectangle {
                                                visible: st.index < st.count - 1
                                                anchors.top: dot.bottom
                                                anchors.bottom: parent.bottom
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                width: 2
                                                color: Kirigami.Theme.highlightColor
                                                opacity: 0.5
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.bottomMargin: Kirigami.Units.largeSpacing
                                            spacing: Kirigami.Units.smallSpacing

                                            RowLayout {
                                                Layout.fillWidth: true

                                                QQC2.TextField {
                                                    Layout.fillWidth: true
                                                    text: st.modelData.name || ""
                                                    placeholderText: i18n("State name")
                                                    onTextEdited: {
                                                        configRoot.scriptList[card.index].states[st.index].name = text;
                                                        configRoot.saveList();
                                                    }
                                                }
                                                QQC2.ToolButton {
                                                    icon.name: "go-up"
                                                    enabled: st.index > 0
                                                    onClicked: configRoot.moveState(card.index, st.index, -1)
                                                }
                                                QQC2.ToolButton {
                                                    icon.name: "go-down"
                                                    enabled: st.index < st.count - 1
                                                    onClicked: configRoot.moveState(card.index, st.index, 1)
                                                }
                                                QQC2.ToolButton {
                                                    icon.name: "edit-delete"
                                                    enabled: st.count > 2
                                                    onClicked: configRoot.mutateStates(card.index, function (states) {
                                                        states.splice(st.index, 1);
                                                    })
                                                }
                                            }

                                            CommandRow {
                                                text: st.modelData.command || ""
                                                placeholder: i18n("Command to switch to this state")
                                                onEdited: function (t) {
                                                    configRoot.scriptList[card.index].states[st.index].command = t;
                                                    configRoot.saveList();
                                                }
                                                onBrowseRequested: function (field) {
                                                    configRoot.browse(field, function (t) {
                                                        configRoot.scriptList[card.index].states[st.index].command = t;
                                                    });
                                                }
                                            }

                                            CommandRow {
                                                browse: false
                                                text: st.modelData.statusCommand || ""
                                                placeholder: i18n("optional: exit 0 = this state is active")
                                                onEdited: function (t) {
                                                    configRoot.scriptList[card.index].states[st.index].statusCommand = t;
                                                    configRoot.saveList();
                                                }
                                            }
                                        }
                                    }
                                }

                                QQC2.Button {
                                    Layout.alignment: Qt.AlignLeft
                                    text: i18n("Add state")
                                    icon.name: "list-add"
                                    onClicked: configRoot.mutateStates(card.index, function (states) {
                                        states.push({ name: "State " + (states.length + 1), command: "", statusCommand: "" });
                                    })
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.alignment: Qt.AlignTop
                            spacing: 0

                            QQC2.ToolButton {
                                icon.name: "go-up"
                                enabled: card.index > 0
                                onClicked: configRoot.move(card.index, -1)
                            }
                            QQC2.ToolButton {
                                icon.name: "go-down"
                                enabled: card.index < configRoot.scriptList.length - 1
                                onClicked: configRoot.move(card.index, 1)
                            }
                            QQC2.ToolButton {
                                icon.name: "edit-delete"
                                onClicked: {
                                    let list = configRoot.scriptList.slice();
                                    list.splice(card.index, 1);
                                    configRoot.commitList(list);
                                }
                            }
                        }
                    }
                }
            }

            QQC2.Button {
                text: i18n("Add script")
                icon.name: "list-add"
                onClicked: {
                    let list = configRoot.scriptList.slice();
                    list.push({
                        id: configRoot.nextId(),
                        name: configRoot.nextName(),
                        icon: "system-run",
                        type: "run",
                        command: ""
                    });
                    configRoot.commitList(list);
                }
            }
        }
    }
}
