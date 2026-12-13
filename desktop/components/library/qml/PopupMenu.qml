// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Window
import QtQuick.Controls as C
import org.kde.kirigami as K

C.Menu {
    id: popup
    property Theme theme: Theme {}
    // Menus may use a flat frosted surface independently of island material.
    property bool frosted: false
    property real frostedBlurRadius: 10
    K.Theme.inherit: false
    K.Theme.colorSet: K.Theme.Window
    K.Theme.backgroundColor: theme.windowColor
    K.Theme.textColor: theme.textColor
    K.Theme.highlightColor: theme.accentColor
    required property Item trigger
    required property Item backdropItem
    property real roomHeight: 10000
    parent: trigger
    popupType: C.Popup.Item
    // Compute from the actual items; native styles differ in how their
    // ListView reports implicit width before the popup is shown.
    implicitWidth: {
        let widest = 0;
        for (let i = 0; i < count; ++i) {
            const item = itemAt(i);
            if (item && item.visible) widest = Math.max(widest, item.implicitWidth);
        }
        return Math.ceil(widest) + leftPadding + rightPadding;
    }
    width: Math.min(implicitWidth, backdropItem.width)
    height: Math.min(implicitHeight, roomHeight)
    x: trigger.width - width
    padding: 8
    margins: 8
    overlap: -6
    modal: false
    // The trigger handles its own clicks so dismissal cannot reopen the menu.
    closePolicy: C.Popup.CloseOnEscape | C.Popup.CloseOnPressOutsideParent
    function positionMenu() {
        const overlay = trigger.C.Overlay.overlay;
        if (!overlay) return;
        const origin = trigger.mapToItem(overlay, 0, 0);
        const below = Math.max(0, overlay.height - origin.y - trigger.height - 14);
        const above = Math.max(0, origin.y - 14);
        const opensBelow = implicitHeight <= below || below >= above;
        roomHeight = opensBelow ? below : above;
        y = opensBelow ? trigger.height + 6 : -height - 6;
    }
    onAboutToShow: positionMenu()
    onOpened: surface.updateSampleOrigin()
    Connections {
        target: popup.visible ? popup.trigger.Window.window : null
        function onHeightChanged() { popup.positionMenu(); }
        function onWidthChanged() { popup.positionMenu(); }
    }
    background: Item {
        id: surface
        property point sampleOrigin: Qt.point(0, 0)
        function updateSampleOrigin() { sampleOrigin = mapToItem(popup.backdropItem, 0, 0); }
        Connections {
            target: popup.visible ? surface.Window.window : null
            function onAfterAnimating() { surface.updateSampleOrigin(); }
        }
        ShaderEffectSource {
            id: backdrop
            visible: false
            sourceItem: popup.visible && popup.theme.shaderEnabled ? popup.backdropItem : null
            live: popup.visible
            hideSource: false
            smooth: true
        }
        ShaderEffect {
            objectName: popup.objectName + "Glass"
            anchors.fill: parent
            visible: (popup.frosted || popup.theme.material !== "solid") && popup.theme.shaderEnabled
            property var source: backdrop
            property vector2d surfaceSize: Qt.vector2d(width, height)
            property vector2d sceneSize: Qt.vector2d(popup.backdropItem.width, popup.backdropItem.height)
            property vector4d sceneRect: Qt.vector4d(surface.sampleOrigin.x / sceneSize.x, surface.sampleOrigin.y / sceneSize.y, width / sceneSize.x, height / sceneSize.y)
            property real cornerRadius: 24
            property real refraction: !popup.frosted && popup.theme.material === "glass" ? .35 : 0
            property real blurRadius: popup.frostedBlurRadius
            fragmentShader: Qt.resolvedUrl(popup.frosted ? "frosted.frag.qsb" : "surface.frag.qsb")
        }
        K.ShadowedRectangle {
            objectName: "sequoiaMenuSurface"
            anchors.fill: parent
            radius: 24
            readonly property real materialAlpha: !popup.theme.shaderEnabled ? 1 : popup.frosted ? (popup.theme.dark ? .82 : .84) : popup.theme.material === "solid" ? 1
                : popup.theme.windowColor.a < 1 ? popup.theme.windowColor.a
                : popup.theme.glass ? (popup.theme.dark ? 168 : 148) / 255 : (popup.theme.dark ? 192 : 184) / 255
            color: Qt.alpha(popup.theme.windowColor, materialAlpha)
            border.width: 1
            border.color: Qt.alpha(popup.theme.textColor, .13)
            shadow.yOffset: 4
            shadow.size: 12
            shadow.color: Qt.rgba(0, 0, 0, .3)
        }
    }
    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: popup.theme.duration } }
    exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: popup.theme.duration } }
}
