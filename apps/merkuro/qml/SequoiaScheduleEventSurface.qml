// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.sequoia.components as S

Rectangle {
    id: surface
    anchors.fill: parent
    property S.Theme theme: S.Theme {}
    required property color calendarColor
    property bool selected: false
    property bool hovered: false
    property bool pressed: false
    radius: S.Tokens.tileRadius
    readonly property real tintStrength: selected ? .34 : pressed ? .30 : hovered ? .25 : .18
    gradient: Gradient {
        GradientStop {
            position: 0
            color: Qt.alpha(Qt.tint(surface.theme.buttonColor, Qt.alpha(surface.calendarColor, surface.tintStrength)), surface.theme.glass ? .72 : 1)
        }
        GradientStop {
            position: 1
            color: Qt.alpha(Qt.tint(surface.theme.windowColor, Qt.alpha(surface.calendarColor, surface.tintStrength + .06)), surface.theme.glass ? .50 : 1)
        }
    }
    border.width: selected ? 1.5 : 1
    border.color: selected ? Qt.alpha(calendarColor, .85) : Qt.alpha(theme.textColor, .17)
    S.NativeRim { anchors.fill: parent; radius: surface.radius; visible: surface.theme.glass }
    Rectangle {
        x: 7; y: 10; width: 3; height: Math.max(0, parent.height - 20)
        radius: 1.5; color: surface.calendarColor
    }
}
