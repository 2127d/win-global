/*
 * SPDX-FileCopyrightText: 2020 Carson Black <uhhadd@gmail.com>
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

import QtQuick
import QtQuick.Controls

import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami

AbstractButton {
    id: controlRoot

    property bool menuIsOpen: false

    signal activated()

    // QMenu opens on press, so we'll replicate that here
    hoverEnabled: true

    // This will trigger even if hoverEnabled has just became true and the
    // mouse cursor is already hovering.
    //
    // In practice, this never works, at least on X11: when menuIsOpen the
    // hover event would not be delivered. Instead we rely on
    // plasmoid.requestActivateIndex signal to filter
    // QEvent::MouseMove events and tell us when to change the index.
    onHoveredChanged: if (hovered && menuIsOpen) { activated(); }

    // You don't actually have to "close" the menu via click/pressed handlers.
    // Instead, the menu will be closed automatically, as by any
    // other "outside of the menu" click event.
    onPressed: activated()

    // The open menu owns the grab. Use only the current index until it
    // closes, even if a stale hover survives the press.
    readonly property bool highlightVisible: down || (hovered && !menuIsOpen)

    Kirigami.MnemonicData.controlType: Kirigami.MnemonicData.SecondaryControl
    Kirigami.MnemonicData.label: text

    // Keep the entire delegate clickable up to the screen edge. Inset
    // only the paint, with identical metrics in every pointer state.
    topPadding: 3
    bottomPadding: 3
    leftPadding: Kirigami.Units.smallSpacing * 2 + 2
    rightPadding: leftPadding

    Accessible.description: i18nc("@info:usagetip", "Open a menu")

    background: Item {
        Rectangle {
            objectName: "globalMenuHighlight"
            anchors.centerIn: parent
            width: Math.max(0, parent.width - 2)
            height: Math.max(0, Math.min(parent.height - 4, controlRoot.implicitContentHeight + 8))
            radius: height / 2
            antialiasing: true
            visible: controlRoot.highlightVisible
            color: Qt.alpha(Kirigami.Theme.textColor, controlRoot.down ? 0.17 : 0.10)
        }
    }

    contentItem: PC3.Label {
        text: controlRoot.Kirigami.MnemonicData.richTextLabel
        textFormat: Text.StyledText
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        color: Kirigami.Theme.textColor
    }
}
