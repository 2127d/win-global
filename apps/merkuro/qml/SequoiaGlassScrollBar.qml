// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T
import org.sequoia.components as S

T.ScrollBar {
    id: glassBar
    S.Theme { id: scrollTheme }
    property bool hoverOnly: false
    property bool panelHovered: false
    opacity: (glassBar.hoverOnly ? glassBar.panelHovered || glassBar.pressed : glassBar.active || glassBar.hovered || glassBar.pressed) ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: scrollTheme.duration } }
    objectName: "sequoiaGlassScrollBar"
    implicitWidth: horizontal ? 100 : 14
    implicitHeight: horizontal ? 14 : 100
    padding: 3
    minimumSize: .08
    hoverEnabled: true
    policy: T.ScrollBar.AsNeeded
    visible: policy === T.ScrollBar.AlwaysOn || (policy !== T.ScrollBar.AlwaysOff && size < 1 && size > 0)
    background: Rectangle {
        radius: Math.min(width, height) / 2
        color: Qt.alpha(scrollTheme.textColor, glassBar.hovered || glassBar.pressed ? .07 : .025)
    }
    contentItem: Rectangle {
        implicitWidth: 8; implicitHeight: 8
        radius: Math.min(width, height) / 2
        color: Qt.alpha(Qt.tint(Qt.tint(scrollTheme.buttonColor, Qt.alpha(scrollTheme.textColor, .16)), Qt.alpha(scrollTheme.accentColor, glassBar.pressed ? .35 : glassBar.hovered ? .20 : .08)), scrollTheme.glass ? .78 : 1)
        border.width: 1
        border.color: Qt.alpha(scrollTheme.textColor, glassBar.pressed ? .55 : .30)
        opacity: 1
        S.NativeRim { anchors.fill: parent; radius: parent.radius; visible: scrollTheme.glass }
        Behavior on color { ColorAnimation { duration: scrollTheme.duration } }
        Behavior on opacity { NumberAnimation { duration: scrollTheme.duration } }
    }
}
