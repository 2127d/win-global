// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Templates as T
import QtQuick.Layouts
T.AbstractButton {
    id: control
    property Theme theme: Theme {}
    property string title: ""
    property string detail: ""
    property color calendarColor: theme.accentColor
    text: title
    Accessible.name: title + ". " + detail
    implicitWidth: 240
    implicitHeight: Math.max(72, implicitContentHeight + topPadding + bottomPadding)
    leftPadding: 18; rightPadding: 12; topPadding: 12; bottomPadding: 12
    hoverEnabled: true
    background: Rectangle {
        radius: 14
        color: Qt.tint(Qt.alpha(control.theme.windowColor, 1), Qt.alpha(control.calendarColor, control.down ? .24 : control.hovered ? .18 : .10))
        border.width: control.visualFocus ? 2 : 1
        border.color: control.visualFocus ? control.theme.accentColor : Qt.alpha(control.calendarColor, .25)
        Rectangle { x: 5; y: 12; width: 3; height: parent.height - 24; radius: 1.5; color: control.calendarColor }
    }
    contentItem: ColumnLayout {
        spacing: 4
        C.Label { Layout.fillWidth: true; text: control.title; font.weight: Font.DemiBold; color: control.theme.textColor; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight }
        C.Label { Layout.fillWidth: true; text: control.detail; color: control.theme.mutedColor; wrapMode: Text.Wrap; visible: text.length > 0 }
    }
}
