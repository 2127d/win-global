// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import org.kde.kirigami as K
C.AbstractButton {
    id: control
    property Theme theme: Theme {}
    property string iconName: ""
    property bool symbolic: iconName.endsWith("-symbolic")
    implicitWidth: Tokens.tileSize; implicitHeight: Tokens.tileSize
    padding: 12; hoverEnabled: true; focusPolicy: Qt.StrongFocus
    Accessible.name: text
    contentItem: Item {
        K.Icon { anchors.centerIn: parent; source: control.iconName; visible:!control.symbolic; width: Tokens.tileIconSize; height: width; opacity: control.enabled ? 1 : .45 }
    }
    NativeActionIcon {
        anchors.centerIn:parent; name:control.iconName; color:control.theme.textColor
        width:Tokens.tileIconSize; height:width; visible:control.symbolic
        opacity:control.enabled ? 1 : .45
    }
    background: Rectangle {
        radius: Tokens.tileRadius
        color: Qt.alpha(control.theme.accentColor, control.down ? .26 : control.hovered ? .14 : 0)
        border.width: control.visualFocus ? Tokens.focusWidth : 0
        border.color: control.theme.accentColor
        Behavior on color { ColorAnimation { duration: control.theme.duration } }
    }
    C.ToolTip.visible: hovered || visualFocus
    C.ToolTip.text: text
    C.ToolTip.delay: hovered ? 500 : 0
}
