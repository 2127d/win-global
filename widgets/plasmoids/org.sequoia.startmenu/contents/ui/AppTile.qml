// SPDX-License-Identifier: MIT
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import org.kde.plasma.components as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

QQC2.AbstractButton {
    id: tile
    objectName: "startAppTile"
    required property var menu
    required property var sourceModel
    required property int entryIndex
    required property var entry
    property bool listStyle: false
    property bool allowPin: true
    property var panelPinState: null
    readonly property string favoriteId: entry?.favoriteId || ""
    readonly property string description: entry?.description || ""
    property bool launching: false
    text: entry?.display || ""
    implicitHeight: listStyle ? 56 : 82
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: text
    Accessible.description: description
    enabled: !launching && !menu.launching
    scale: launching && menu.configuration.shrinkOnLaunch ? 0.78 : (down ? 0.95 : 1)
    Behavior on scale { NumberAnimation { duration: tile.menu.motionDuration / 2; easing.type: Easing.OutCubic } }
    onClicked: {
        launching = true;
        menu.launch(sourceModel, entryIndex);
        releaseTimer.restart();
    }
    Timer { id: releaseTimer; interval: tile.menu.motionDuration + 80; onTriggered: tile.launching = false }
    background: Rectangle {
        radius: tile.listStyle ? 13 : 16
        color: Qt.alpha(Kirigami.Theme.textColor, tile.down ? 0.14 : tile.hovered ? 0.08 : 0)
        border.width: tile.visualFocus ? 2 : 0
        border.color: tile.menu.accentColor
        Behavior on color { ColorAnimation { duration: tile.menu.feedbackDuration } }
    }
    contentItem: Item {
        Kirigami.Icon {
            id: appIcon
            objectName: "startAppIcon"
            source: tile.entry?.decoration || "application-x-executable"
            width: tile.listStyle ? 32 : 36
            height: width
            x: tile.listStyle ? 12 : (parent.width - width) / 2
            y: tile.listStyle ? (parent.height - height) / 2 : 9
        }
        Text {
            x: tile.listStyle ? 54 : 3
            y: tile.listStyle ? (tile.description ? 10 : (parent.height - height) / 2) : 48
            width: parent.width - x - (tile.listStyle ? 12 : 3)
            text: tile.text
            color: tile.menu.textColor
            font.pixelSize: tile.listStyle ? 13 : 12
            horizontalAlignment: tile.listStyle ? Text.AlignLeft : Text.AlignHCenter
            elide: Text.ElideRight
            maximumLineCount: tile.listStyle ? 1 : 2
            wrapMode: tile.listStyle ? Text.NoWrap : Text.Wrap
        }
        Text {
            visible: tile.listStyle && tile.description.length > 0
            x: 54; y: 29; width: parent.width - 66
            text: tile.description
            color: tile.menu.secondaryColor
            font.pixelSize: 11
            elide: Text.ElideRight
        }
    }
    // Keep placement in this menu window and anchor it to this tile's icon.
    // The attached singleton can be shared with controls in other Plasma windows.
    QQC2.ToolTip {
        objectName: "startAppToolTip"
        parent: appIcon
        popupType: Controls.Popup.Item
        x: Math.round((appIcon.width - width) / 2)
        y: -height - Kirigami.Units.smallSpacing
        visible: tile.hovered && tile.enabled && tile.visible && tile.menu.opened && !contextMenu.opened
        delay: 800
        text: tile.description ? tile.text + "\n" + tile.description : tile.text
    }
    function openContextMenu() {
        if (allowPin && (favoriteId || menu.backend.panelLauncherUrl(entry))) contextMenu.popup();
    }
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: tile.openContextMenu()
    }
    Keys.onMenuPressed: openContextMenu()
    QQC2.Menu {
        id: contextMenu
        objectName: "startAppContextMenu"
        onAboutToShow: tile.panelPinState = tile.menu.backend.panelPinState(tile.entry)
        QQC2.MenuItem {
            text: tile.menu.backend.isPinned(tile.favoriteId) ? qsTr("Unpin from Start") : qsTr("Pin to Start")
            icon.name: "pin"
            enabled: !!tile.favoriteId
            onTriggered: tile.menu.backend.togglePin(tile.favoriteId)
        }
        QQC2.MenuItem {
            objectName: "pinAppToPanel"
            text: qsTr("Pin to panel")
            icon.name: "pin"
            visible: tile.panelPinState !== null
            height: visible ? implicitHeight : 0
            enabled: tile.panelPinState?.enabled ?? false
            onTriggered: tile.menu.backend.pinToPanel(tile.entry)
        }
        QQC2.MenuItem {
            text: qsTr("Move earlier")
            visible: tile.menu.backend.isPinned(tile.favoriteId)
            height: visible ? implicitHeight : 0
            onTriggered: tile.menu.backend.movePin(tile.favoriteId, -1)
        }
        QQC2.MenuItem {
            text: qsTr("Move later")
            visible: tile.menu.backend.isPinned(tile.favoriteId)
            height: visible ? implicitHeight : 0
            onTriggered: tile.menu.backend.movePin(tile.favoriteId, 1)
        }
    }
}
