// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as C
import org.sequoia.components as S
C.CheckBox {
    id: control
    objectName: "sequoiaCalendarIndicator"
    property S.Theme theme: S.Theme {}
    property color color: theme.accentColor
    implicitWidth: 26; implicitHeight: 28
    padding: 4
    contentItem: Item {}
    indicator: Rectangle {
        objectName: "sequoiaCalendarIndicatorCircle"
        x: (control.width - width) / 2
        y: (control.height - height) / 2
        width: 14; height: 14; radius: 7
        color: control.checked ? control.color : "transparent"
        border.width: 1.5; border.color: control.color
        Rectangle {
            anchors.fill: parent; anchors.margins: -3
            radius: width / 2; color: "transparent"
            border.width: 1; border.color: control.theme.accentColor
            visible: control.visualFocus
        }
    }
}
