import QtQuick
import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: i18n("Scripts")
        icon: "system-run"
        source: "ConfigScripts.qml"
    }
    ConfigCategory {
        name: i18n("General")
        icon: "preferences-desktop-icons"
        source: "ConfigGeneral.qml"
    }
}
