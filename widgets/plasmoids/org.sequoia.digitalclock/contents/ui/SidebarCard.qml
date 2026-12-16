// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami
import "SequoiaPopup" as Popup

// Shared translucent material for notification stacks and widget islands.
Popup.Surface {
    id: card
    readonly property bool islandGlass: Window.window?.sidebarGlass ?? false
    readonly property real secondaryOpacity: islandGlass ? 0.88 : 0.65
    // The native style includes this surface in the sidebar's rounded blur mask.
    property bool sequoiaSidebarBlur: true
    radius: 24
    elevated: false
    objectName: "sidebarCard"
    color: islandGlass ? "transparent"
                       : Qt.alpha(Qt.tint(base, Qt.alpha(Kirigami.Theme.highlightColor, 0.12)), dark ? 0.78 : 0.68)
    border.width: islandGlass ? 0 : focused ? Popup.Tokens.focusWidth : 1
    border.color: focused ? Kirigami.Theme.highlightColor : Qt.rgba(1, 1, 1, dark ? 0.15 : 0.24)

    Loader {
        anchors.fill: parent
        active: card.islandGlass
        sourceComponent: Popup.GlassSurface {
            objectName: "sidebarGlassSurface"
            islandGlass: true
            radius: card.radius
            pressed: card.pressed
            focused: card.focused
        }
    }
}
