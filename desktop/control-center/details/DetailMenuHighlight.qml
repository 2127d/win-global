// SPDX-License-Identifier: MIT
import QtQuick
import "SequoiaPopup" as Popup

Loader {
    id: highlight
    property bool pressed: false
    property bool focused: false
    property real radius: height / 2
    active: visible
    sourceComponent: parent?.menu?.liquidGlass ? glassPill : accent

    Component {
        id: glassPill
        Popup.GlassSurface {
            islandGlass: true
            radius: highlight.radius
            pressed: highlight.pressed
            focused: highlight.focused
        }
    }
    Component {
        id: accent
        Popup.MenuHighlight {
            radius: highlight.radius
            pressed: highlight.pressed
            focused: highlight.focused
        }
    }
}
