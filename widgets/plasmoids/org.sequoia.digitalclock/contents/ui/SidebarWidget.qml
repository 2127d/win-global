// SPDX-License-Identifier: MIT
import QtQuick
import org.kde.kirigami as Kirigami

// Widget material is independent of the opaque notification cards.
SidebarCard {
    radius: 26
    color: Qt.alpha(Qt.tint(base, Qt.alpha(Kirigami.Theme.highlightColor, 0.12)), dark ? 0.78 : 0.68)
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, dark ? 0.28 : 0.65)
}
