// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick

// Use the same live accent glass as Sequoia's desktop context menus.
AccentGlass {
    objectName: "sequoiaMenuHighlight"
    property Theme theme: Theme {}
    property bool highlighted: false
    property bool hovered: false
    property bool emphasized: false
    focused: emphasized
    implicitHeight: Tokens.controlHeight
    implicitWidth: 240
    visible: enabled && (highlighted || hovered || pressed || focused)
    accentColor: theme.accentColor
    glass: theme.glass
}
