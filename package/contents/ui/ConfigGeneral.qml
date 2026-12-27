import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.iconthemes as KIconThemes

KCM.SimpleKCM {
    id: configRoot

    property string cfg_iconName: "system-run"

    Kirigami.FormLayout {
        anchors.left: parent.left
        anchors.right: parent.right

        RowLayout {
            Kirigami.FormData.label: i18n("Panel icon:")

            QQC2.Button {
                icon.name: cfg_iconName || "system-run"
                text: cfg_iconName || "system-run"
                onClicked: iconDialog.open()
            }
            QQC2.Button {
                icon.name: "edit-reset"
                text: i18n("Default")
                enabled: cfg_iconName !== "system-run"
                onClicked: cfg_iconName = "system-run"
            }
        }

        KIconThemes.IconDialog {
            id: iconDialog
            onIconNameChanged: function (iconName) {
                if (iconName)
                    cfg_iconName = iconName;
            }
        }
    }
}
