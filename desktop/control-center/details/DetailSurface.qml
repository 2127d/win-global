// SPDX-License-Identifier: MIT
import QtQuick
import org.kde.kirigami as Kirigami
import "SequoiaPopup" as Popup

Popup.GlassSurface {
    // Panel Islands removes the dialog borders even when the KWin lens is off.
    // Keep the contrast layer inside each island so the gaps stay transparent.
    readonly property bool floating: islandGlass || Window.window?.borders === 0
    readonly property color floatingColor: Qt.alpha(Qt.tint(stateColor, dark ? "#a5021128" : "#55ffffff"),
                                                   dark ? 0.73 : 0.70)
    readonly property color secondaryTextColor: Qt.alpha(Kirigami.Theme.textColor, floating ? 0.93 : 0.82)
    color: floating ? floatingColor : Qt.alpha(stateColor, dark ? 0.58 : 0.46)
}
