// SPDX-License-Identifier: MIT
import QtQuick
import org.kde.kirigami as Kirigami
import "SequoiaPopup" as Popup

// Shared translucent material for notification stacks and widget islands.
Popup.Surface {
    // The native style includes this surface in the sidebar's rounded blur mask.
    readonly property bool sequoiaSidebarBlur: true
    radius: 24
    elevated: false
    objectName: "sidebarCard"
    color: Qt.alpha(Qt.tint(base, Qt.alpha(Kirigami.Theme.highlightColor, 0.12)), dark ? 0.78 : 0.68)
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, dark ? 0.28 : 0.65)
}
