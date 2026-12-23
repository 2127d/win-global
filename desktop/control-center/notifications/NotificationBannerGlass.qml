// SPDX-License-Identifier: MIT
import QtQuick
import org.kde.plasma.workspace.dbus as DBus
import "../details" as Details

// Keep Plasma's window, rounded blur mask, padding and native shadow. Replace
// only the background paint, and only when the clock's glass effect is loaded.
Details.DetailSurface {
    id: banner
    objectName: "notificationBannerGlass"
    required property QtObject popup
    property bool effectLoaded: false
    readonly property Item frame: {
        for (const child of popup.contentItem.children) {
            if (child !== parent && child.children.some(item => item.imagePath === "dialogs/background"))
                return child;
        }
        return null;
    }
    islandGlass: true
    visible: effectLoaded && frame !== null
    z: -1
    x: -popup.leftPadding
    y: -popup.topPadding
    width: popup.width
    height: popup.height
    radius: 24
    shadow.size: 0

    Binding {
        target: banner.frame
        property: "opacity"
        value: 0
        when: banner.visible
    }

    Component.onCompleted: DBus.SessionBus.asyncCall({
        service: "org.kde.KWin", path: "/Effects", iface: "org.kde.kwin.Effects",
        member: "isEffectLoaded", arguments: ["sequoia_liquid_glass_v6"], signature: "(s)"
    }, reply => banner.effectLoaded = reply.value === true,
       () => banner.effectLoaded = false)
}
