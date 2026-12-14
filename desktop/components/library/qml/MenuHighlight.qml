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
    // Delegates can outlive the theme supplied by a closing menu.
    visible: theme !== null && enabled && (highlighted || hovered || pressed || focused)
    accentColor: theme?.accentColor ?? "transparent"
    glass: theme?.glass ?? false
}
