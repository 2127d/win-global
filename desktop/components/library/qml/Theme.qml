// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.kirigami as K
QtObject {
    property string material: Desktop.material
    // System inherits the host palette; explicit light/dark enables isolated previews.
    property string mode: "system"
    property bool shaderEnabled: true
    property bool reducedMotion: false
    readonly property bool glass: material === "glass"
    // Match the compositor's shallow menu lens for app-rendered glass.
    readonly property real glassRefraction: glass ? .52 : 0
    readonly property bool translucent: material !== "solid"
    readonly property bool dark: mode === "dark" || (mode === "system" && K.Theme.backgroundColor.hslLightness < .5)
    readonly property color windowColor: mode === "system" ? K.Theme.backgroundColor : dark ? "#252629" : "#f2f3f5"
    readonly property color buttonColor: mode === "system" ? buttonPalette.K.Theme.backgroundColor : dark ? "#303135" : "#ffffff"
    readonly property color textColor: mode === "system" ? K.Theme.textColor : dark ? "#f2f3f5" : "#24262b"
    readonly property color mutedColor: mode === "system" ? K.Theme.disabledTextColor : dark ? "#adb0b8" : "#666b75"
    readonly property color accentColor: mode === "system" ? K.Theme.highlightColor : dark ? "#8db3ff" : "#2463d4"
    readonly property int duration: reducedMotion ? 0 : Tokens.transition
    readonly property int selectionDuration: reducedMotion ? 0 : Tokens.selectionTransition
    property QtObject buttonPalette: QtObject { K.Theme.inherit: false; K.Theme.colorSet: K.Theme.Button }
}
