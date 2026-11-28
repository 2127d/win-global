// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import org.kde.kirigami as K
ActionPill {
    id: control
    property string label: ""
    property bool ellipsis: false
    implicitWidth: Tokens.controlHeight
    implicitHeight: Tokens.controlHeight
    leftPadding: 12; rightPadding: 12
    Accessible.name: label
    contentItem: Item {
        NativeActionIcon {
            anchors.centerIn: parent; width: 18; height: 18; visible: !control.ellipsis; name: control.icon.name; color: control.theme.textColor }
        C.Label { anchors.centerIn: parent; visible: control.ellipsis; text: "⋯"; font.pixelSize: 24; color: control.theme.textColor }
    }
    C.ToolTip.visible: hovered || visualFocus
    C.ToolTip.text: label
    C.ToolTip.delay: 500
}
