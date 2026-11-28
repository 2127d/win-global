// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Templates as T
import QtQuick.Layouts
T.CheckBox {
    id: control
    property Theme theme: Theme {}
    implicitWidth: implicitContentWidth + 28
    implicitHeight: Math.max(42, implicitContentHeight + 20)
    padding: 14; topPadding: 10; bottomPadding: 10
    hoverEnabled: true; focusPolicy: Qt.StrongFocus
    indicator: null
    contentItem: RowLayout {
        spacing: 10; opacity: control.enabled ? 1 : .45
        Rectangle {
            implicitWidth: 20; implicitHeight: 20; radius: 6
            color: control.checked ? control.theme.accentColor : "transparent"
            border.width: 1; border.color: control.checked ? control.theme.accentColor : control.theme.mutedColor
            NativeActionIcon { anchors.fill: parent; anchors.margins: 3; name: "checkmark-symbolic"; color: control.theme.windowColor; visible: control.checked }
        }
        C.Label { Layout.fillWidth: true; text: control.text; color: control.theme.textColor; wrapMode: Text.WordWrap }
    }
    background: Panel {
        theme: control.theme; radius: height/2; emphasized: control.visualFocus
        color: Qt.alpha(Qt.tint(control.theme.buttonColor,Qt.alpha(control.theme.accentColor,control.checked ? .18 : control.hovered ? .10 : 0)),control.theme.glass ? .50 : 1)
    }
}
