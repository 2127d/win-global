// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Templates as T
import QtQuick.Layouts
T.RadioButton {
    id: control
    property Theme theme: Theme {}
    property string description: ""
    implicitWidth: 260; implicitHeight: Math.max(82, implicitContentHeight + 24)
    padding: 12; hoverEnabled: true; focusPolicy: Qt.StrongFocus
    Accessible.description: description
    indicator: null
    background: Panel { theme: control.theme; radius: 18; accent: control.checked; emphasized: control.visualFocus || control.checked; tint: control.hovered ? .65 : .42 }
    contentItem: RowLayout {
        spacing: 12; opacity: control.enabled ? 1 : .45
        Rectangle {
            implicitWidth: 20; implicitHeight: 20; radius: 10; color: "transparent"
            border.width: 2; border.color: control.checked ? control.theme.accentColor : control.theme.mutedColor
            Rectangle { anchors.centerIn: parent; width: 10; height: 10; radius: 5; visible: control.checked; color: control.theme.accentColor }
        }
        ColumnLayout {
            Layout.fillWidth: true; spacing: 4
            C.Label { Layout.fillWidth: true; text: control.text; font.weight: Font.DemiBold; color: control.theme.textColor; wrapMode: Text.WordWrap }
            C.Label { Layout.fillWidth: true; text: control.description; color: control.theme.mutedColor; wrapMode: Text.WordWrap; font.pixelSize: 12; visible: text.length > 0 }
        }
    }
}
