import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

// A command input that wraps and grows with its content, optionally with a
// Browse… button (handled by the parent through browseRequested).
RowLayout {
    id: row

    property string text
    property string placeholder
    property bool browse: true

    // The user changed the text
    signal edited(string text)
    signal browseRequested(var field)

    Layout.fillWidth: true

    QQC2.TextArea {
        id: area
        Layout.fillWidth: true
        text: row.text
        placeholderText: row.placeholder
        font: Kirigami.Theme.fixedWidthFont
        wrapMode: TextEdit.Wrap
        onTextEdited: row.edited(text)
    }
    QQC2.Button {
        visible: row.browse
        Layout.alignment: Qt.AlignTop
        text: i18n("Browse…")
        icon.name: "document-open"
        onClicked: row.browseRequested(area)
    }
}
