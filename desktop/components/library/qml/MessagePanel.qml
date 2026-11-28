// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts

Panel {
    id: panel
    property string text: ""
    property string severity: "information"
    property bool dismissible: true
    readonly property alias dismissButton: closeButton
    signal dismissed()
    readonly property color tone: severity === "success" ? (theme.dark ? "#85d3a4" : "#17653a")
        : severity === "warning" ? (theme.dark ? "#f5ca72" : "#805600")
        : severity === "error" ? (theme.dark ? "#ffb4ab" : "#b3261e") : theme.accentColor
    implicitWidth: 420; implicitHeight: contents.implicitHeight + 24
    radius: 18
    color: Qt.tint(Qt.alpha(theme.windowColor, surfaceOpacity), Qt.alpha(tone, .08))
    Accessible.role: Accessible.AlertMessage
    Accessible.name: text
    RowLayout {
        id: contents
        anchors.fill: parent; anchors.margins: 12; spacing: 12
        NativeActionIcon {
            implicitWidth: 22; implicitHeight: 22; color: panel.tone
            name: panel.severity === "success" ? "checkmark-symbolic" : panel.severity === "warning" ? "dialog-warning" : panel.severity === "error" ? "dialog-error" : "dialog-information"
        }
        C.Label { Layout.fillWidth: true; Layout.minimumWidth: 0; text: panel.text; textFormat: Text.PlainText; wrapMode: Text.WordWrap; color: panel.theme.textColor }
        CircleButton {
            id: closeButton; theme: panel.theme; visible: panel.dismissible
            implicitWidth: 34; implicitHeight: 34; label: qsTr("Dismiss message"); icon.name: "window-close"
            onClicked: panel.dismissed()
        }
    }
}
