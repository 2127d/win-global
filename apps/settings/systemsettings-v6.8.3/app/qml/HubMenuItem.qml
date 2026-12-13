// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts

AppearancePillMenuItem {
    id: control
    property string symbol: {
        const symbols = {"window-pin":"pin", "edit-clear-history":"clock", "view-grid":"all", "user-identity":"system",
            "preferences-desktop-theme":"palette", "preferences-desktop-wallpaper":"image", "system-lock-screen":"lock",
            "preferences-desktop-color":"palette", "preferences-desktop-icons":"all", "preferences-desktop-cursors":"pointer",
            "weather-clear-night":"clock", "view-refresh":"refresh", "system-software-update":"refresh"};
        return symbols[icon.name] || "settings-solid";
    }
    // The checkable menu item owns input and accessibility; its visual switch
    // lives in the layout instead of overlapping the icon and label.
    indicator: Item { width: 0; height: 0; visible: false }
    leftPadding: 10; rightPadding: 10
    contentItem: RowLayout {
        spacing: 10
        layoutDirection: control.mirrored ? Qt.RightToLeft : Qt.LeftToRight
        HubIcon { symbol: control.symbol; implicitWidth: 18; implicitHeight: 18; color: control.enabled ? control.theme.textColor : control.theme.mutedColor }
        C.Label { objectName: control.objectName + "Label"; text: control.text; color: control.enabled ? control.theme.textColor : control.theme.mutedColor; font: control.font; Layout.fillWidth: true; elide: Text.ElideRight }
        Rectangle {
            objectName: control.objectName + "Toggle"
            visible: control.checkable
            Layout.preferredWidth: 34; Layout.preferredHeight: 20
            Layout.leftMargin: 10; Layout.alignment: Qt.AlignVCenter
            radius: 10
            color: control.checked ? control.theme.accentColor : Qt.alpha(control.theme.textColor, .22)
            opacity: control.enabled ? 1 : .5
            Rectangle {
                width: 14; height: 14; radius: 7; y: 3
                x: (control.checked !== control.mirrored) ? parent.width - width - 3 : 3
                color: "white"
                Behavior on x { NumberAnimation { duration: control.theme.duration } }
            }
        }
    }
}
