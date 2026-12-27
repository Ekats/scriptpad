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
        scriptList = Utils.parseScriptList(cfg_scripts);
        // Entries without ids cannot keep runtime state across edits.
        let missing = false;
        for (let i = 0; i < scriptList.length; i++) {
            if (!scriptList[i].id) {
                scriptList[i].id = nextId();
                missing = true;
            }
        }
        if (missing)
            saveList();
    }

    function saveList() {
        cfg_scripts = JSON.stringify(scriptList);
    }

    // Replace the list so the Repeater rebuilds its delegates.
    function commitList(list) {
        scriptList = list;
        saveList();
    }

    function nextId() {
        let max = 0;
        for (let i = 0; i < scriptList.length; i++) {
            let n = parseInt(scriptList[i].id, 10);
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
            entry.states = [
                { name: "State 1", command: entry.command || "", statusCommand: "" },
                { name: "State 2", command: "", statusCommand: "" }
            ];
            delete entry.command;
        } else if (type !== "toggle" && entry.type === "toggle") {
            entry.command = (entry.states && entry.states[0] && entry.states[0].command) || "";
            delete entry.states;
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

    Kirigami.FormLayout {
        anchors.left: parent.left
        anchors.right: parent.right

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Scripts")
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
                            RowLayout {
                                visible: !card.isToggle
                                Layout.fillWidth: true

                                QQC2.TextArea {
                                    id: commandField
                                    Layout.fillWidth: true
                                    text: card.modelData.command || ""
                                    placeholderText: i18n("e.g. ~/bin/backup.sh --quick")
                                    font.family: "Monospace"
                                    wrapMode: TextEdit.Wrap
                                    onTextEdited: {
                                        configRoot.scriptList[card.index].command = text;
                                        configRoot.saveList();
                                    }
                                }
                                QQC2.Button {
                                    Layout.alignment: Qt.AlignTop
                                    text: i18n("Browse…")
                                    icon.name: "document-open"
                                    onClicked: {
                                        fileDialog.targetField = commandField;
                                        fileDialog.targetApply = function (t) {
                                            configRoot.scriptList[card.index].command = t;
                                        };
                                        fileDialog.open();
                                    }
                                }
                            }

                            // Toggle: chain of states
                            QQC2.Label {
                                visible: card.isToggle
                                text: i18n("States:")
                            }
                            ColumnLayout {
                                visible: card.isToggle
                                Layout.fillWidth: true
                                spacing: 0

                                Repeater {
                                    model: card.isToggle ? (card.modelData.states || []) : []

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

                                            RowLayout {
                                                Layout.fillWidth: true

                                                QQC2.TextField {
                                                    id: stateCommandField
                                                    Layout.fillWidth: true
                                                    text: st.modelData.command || ""
                                                    placeholderText: i18n("Command to switch to this state")
                                                    font.family: "Monospace"
                                                    onTextEdited: {
                                                        configRoot.scriptList[card.index].states[st.index].command = text;
                                                        configRoot.saveList();
                                                    }
                                                }
                                                QQC2.Button {
                                                    text: i18n("Browse…")
                                                    icon.name: "document-open"
                                                    onClicked: {
                                                        fileDialog.targetField = stateCommandField;
                                                        fileDialog.targetApply = function (t) {
                                                            configRoot.scriptList[card.index].states[st.index].command = t;
                                                        };
                                                        fileDialog.open();
                                                    }
                                                }
                                            }

                                            QQC2.TextField {
                                                Layout.fillWidth: true
                                                text: st.modelData.statusCommand || ""
                                                placeholderText: i18n("optional: exit 0 = this state is active")
                                                font.family: "Monospace"
                                                onTextEdited: {
                                                    configRoot.scriptList[card.index].states[st.index].statusCommand = text;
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
