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
        return symbols[icon.name] || "settings";
    }
    contentItem: RowLayout {
        spacing: 10
        layoutDirection: control.mirrored ? Qt.RightToLeft : Qt.LeftToRight
        HubIcon { symbol: control.symbol; implicitWidth: 18; implicitHeight: 18; color: control.enabled ? control.theme.textColor : control.theme.mutedColor }
        C.Label { text: control.text; color: control.enabled ? control.theme.textColor : control.theme.mutedColor; font: control.font; Layout.fillWidth: true; elide: Text.ElideRight }
    }
}
