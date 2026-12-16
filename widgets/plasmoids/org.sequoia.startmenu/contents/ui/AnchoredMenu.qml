// SPDX-License-Identifier: MIT
pragma ComponentBehavior: Bound
import QtQuick
import "SequoiaPopup" as Popup
import QtQuick.Window
import org.kde.plasma.workspace.dbus as DBus
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC
import org.kde.kirigami as Kirigami

PlasmaCore.Dialog {
    id: popup
    // One effect check per popup, shared by every highlight in its list.
    readonly property DBus.DBusPendingReply glassQuery: visible ? DBus.SessionBus.asyncCall({
        service: "org.kde.KWin", path: "/Effects", iface: "org.kde.kwin.Effects",
        member: "isEffectLoaded", arguments: ["sequoia_liquid_glass_v6"], signature: "(s)"
    }) : null
    readonly property bool liquidGlass: !!glassQuery?.isValid && glassQuery.value === true
    property Item anchor
    property bool above: false
    property real menuWidth: 220
    property alias model: entries.model
    property int currentIndex: 0
    property bool restoreFocus: false
    signal triggered(int index)
    signal dismissed(bool restoreFocus)
    visible: false
    transientParent: anchor ? anchor.Window.window : null
    location: PlasmaCore.Types.Floating
    type: PlasmaCore.Dialog.PopupMenu
    hideOnWindowDeactivate: true
    // Dialog supplies the theme's rounded mask, shadow and native blur region.
    backgroundHints: PlasmaCore.Dialog.StandardBackground

    function reposition() {
        if (!anchor) return;
        const point = anchor.mapToGlobal(0, 0);
        x = Math.round(above ? point.x + anchor.width - width : point.x);
        y = Math.round(above ? point.y - height - 4 : point.y + anchor.height + 4);
    }
    function openAt(item, index) {
        anchor = item;
        currentIndex = Math.max(0, index);
        restoreFocus = false;
        reposition();
        visible = true;
        reposition();
        requestActivate();
        content.forceActiveFocus();
    }
    function closeMenu(returnFocus) {
        if (!visible) return;
        restoreFocus = returnFocus;
        if (returnFocus && anchor) anchor.forceActiveFocus();
        visible = false;
    }
    function choose(index) {
        closeMenu(true);
        triggered(index);
    }
    onWidthChanged: if (visible) reposition()
    onHeightChanged: if (visible) reposition()
    onVisibleChanged: if (!visible) dismissed(restoreFocus)

    mainItem: FocusScope {
        id: content
        width: Math.max(1, popup.menuWidth - popup.margins.left - popup.margins.right)
        height: entries.contentHeight + 8
        focus: true
        Keys.onEscapePressed: popup.closeMenu(true)
        Keys.onUpPressed: popup.currentIndex = (popup.currentIndex + entries.count - 1) % entries.count
        Keys.onDownPressed: popup.currentIndex = (popup.currentIndex + 1) % entries.count
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Home) { popup.currentIndex = 0; event.accepted = true; }
            else if (event.key === Qt.Key_End) { popup.currentIndex = entries.count - 1; event.accepted = true; }
        }
        Keys.onReturnPressed: if (entries.count) popup.choose(popup.currentIndex)
        Keys.onEnterPressed: if (entries.count) popup.choose(popup.currentIndex)
        Keys.onSpacePressed: if (entries.count) popup.choose(popup.currentIndex)
        Keys.onTabPressed: popup.closeMenu(true)
        ListView {
            id: entries
            anchors.fill: parent
            anchors.margins: 4
            interactive: false
            currentIndex: popup.currentIndex
            delegate: PC.AbstractButton {
                id: entry
                required property int index
                required property var model
                readonly property var entryData: model.display !== undefined ? model : popup.model[index]
                readonly property string iconName: entryData?.decoration || ""
                // Use dedicated local assets for session actions, independently
                // of theme icons or previously cached system-icon artwork.
                readonly property string bundledFile: {
                    if (iconName === "system-lock-screen" || iconName === "system-lock-screen-symbolic")
                        return "start-lock.svg";
                    if (iconName === "system-switch-user" || iconName === "system-switch-user-symbolic")
                        return "start-switch-user.svg";
                    return ["system-shutdown", "system-reboot", "system-suspend", "system-suspend-hibernate", "system-log-out"].indexOf(iconName) >= 0
                        ? iconName + ".svg" : "";
                }
                width: entries.width
                height: 38
                text: entryData?.display || ""
                hoverEnabled: true
                Accessible.name: text
                onHoveredChanged: if (hovered) popup.currentIndex = index
                onClicked: popup.choose(index)
                padding: 0
                background: Loader {
                    visible: entry.enabled && entry.index === popup.currentIndex
                    active: visible
                    sourceComponent: popup.liquidGlass ? glassPill : accent
                    Component {
                        id: glassPill
                        Popup.GlassSurface {
                            islandGlass: true
                            radius: height / 2
                            pressed: entry.down
                            focused: entry.visualFocus
                        }
                    }
                    Component {
                        id: accent
                        Popup.MenuHighlight { pressed: entry.down; focused: entry.visualFocus }
                    }
                }
                contentItem: Item {
                    Kirigami.Icon {
                        id: icon
                        objectName: "startDropdownIcon-" + entry.iconName
                        visible: !!entry.iconName
                        source: entry.bundledFile ? Qt.resolvedUrl("../icons/" + entry.bundledFile) : entry.iconName
                        isMask: !!entry.bundledFile
                        color: Kirigami.Theme.textColor
                        width: 18; height: 18
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: icon.visible ? 34 : 8
                        width: parent.width - x - 8
                        text: entry.text
                        color: Kirigami.Theme.textColor
                        font.pixelSize: 13
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
