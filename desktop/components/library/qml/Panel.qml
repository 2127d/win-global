// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
Kirigami.ShadowedRectangle {
    id: panel
    property Theme theme: Theme {}
    property bool followMaterial: true
    property bool accent: false
    property bool emphasized: false
    property real tint: 0.42
    radius: Tokens.panelRadius
    readonly property real surfaceOpacity: followMaterial ? (panel.theme.material === "solid" ? 1 : .78 + .20 * tint) : tint
    color: Qt.alpha(accent ? Qt.tint(panel.theme.windowColor, Qt.alpha(panel.theme.accentColor, .18)) : panel.theme.windowColor, surfaceOpacity)
    border.width: emphasized ? 1.5 : theme.glass ? 0 : 1
    border.color: emphasized ? Qt.alpha(panel.theme.accentColor, 0.65) : Qt.alpha(panel.theme.textColor, .10)
    shadow.size: theme.glass ? 0 : height > 64 ? 10 : 4
    shadow.yOffset: height > 64 ? 3 : 1
    shadow.color: Qt.rgba(0, 0, 0, theme.dark ? .20 : .10)
    NativeRim {
        objectName: "panelGlassRim"
        anchors.fill: parent
        radius: panel.radius
        visible: panel.theme.glass && !panel.emphasized
    }
}
