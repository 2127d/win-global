// SPDX-License-Identifier: MIT
import QtQuick
import "Palettes.js" as Palettes

Item {
    id: scene
    objectName: "sequoiaBlueHour"
    property bool animate: true
    property real speed: 1
    property real intensity: 1
    property bool showTitle: true
    property bool darkMode: false
    property string paletteId: "blue"
    readonly property var selectedPalette: Palettes.find(paletteId)
    readonly property color baseTone: darkMode ? "#080e20" : "#cde4ff"
    readonly property color titleTone: darkMode ? "#a8ceff" : "#3974ce"
    readonly property color accentTone: Qt.hsla((0.61 + selectedPalette.hue + 1) % 1, 0.85 * selectedPalette.saturation, darkMode ? .65 : .55, 1)
    readonly property real hueSpread: selectedPalette.spread === undefined ? 1 : selectedPalette.spread
    function tint(tone) {
        const distance = (tone.hslHue - .61 + 1.5) % 1 - .5;
        return Qt.hsla((.61 + selectedPalette.hue + distance * hueSpread + 1) % 1, tone.hslSaturation * selectedPalette.saturation, tone.hslLightness, 1);
    }
    readonly property real titlePixelSize: Math.min(width * 0.082, height * 0.155)
    // Every oscillator is an integer harmonic of this 120-second cycle.
    // Pausing retains the current frame, and resuming never jumps backward.
    property real phase: 0
    readonly property bool accelerated: GraphicsInfo.api !== GraphicsInfo.Software

    Timer {
        // A full-screen shader does not need to follow a 144/200 Hz monitor.
        // Advance by elapsed time so a delayed frame does not slow the bloom.
        interval: 34
        repeat: true
        running: scene.animate && scene.visible && scene.accelerated
        property double previousTick: 0
        onRunningChanged: previousTick = Date.now()
        Component.onCompleted: previousTick = Date.now()
        onTriggered: {
            const now = Date.now();
            // Discard long suspend gaps and backwards wall-clock adjustments.
            const elapsed = Math.max(0, Math.min(250, now - previousTick));
            previousTick = now;
            scene.phase = (scene.phase + elapsed * Math.max(0.25, scene.speed) / 120000) % 1;
        }
    }

    Rectangle { anchors.fill: parent; color: scene.tint(scene.baseTone) }
    Item {
        id: lettering
        visible: scene.accelerated
        anchors.fill: parent
        Text {
            anchors.centerIn: parent
            text: "Sequoia Eleven"
            color: "white"
            font.family: "Noto Sans"
            font.weight: Font.DemiBold
            font.pixelSize: scene.titlePixelSize
            font.letterSpacing: -scene.titlePixelSize * 0.045
            renderType: Text.QtRendering
            visible: scene.showTitle
        }
    }
    ShaderEffectSource {
        id: titleTexture
        sourceItem: lettering
        hideSource: scene.accelerated
        visible: false
        live: true
        // Static glyph texture: bounded even on a 4K or ultrawide desktop.
        textureSize: Qt.size(Math.min(2560, Math.max(1, scene.width)), Math.min(1440, Math.max(1, scene.height)))
    }
    ShaderEffect {
        anchors.fill: parent
        visible: scene.accelerated
        property variant titleMask: titleTexture
        property vector2d resolution: Qt.vector2d(width, height)
        property vector2d maskSize: Qt.vector2d(titleTexture.textureSize.width, titleTexture.textureSize.height)
        property real phase: scene.phase
        property real intensity: scene.intensity
        property real darkness: scene.darkMode ? 1 : 0
        property real hueShift: scene.selectedPalette.hue
        property real hueSpread: scene.hueSpread
        property real saturationScale: scene.selectedPalette.saturation
        fragmentShader: Qt.resolvedUrl("../shaders/blue-hour.frag.qsb")
    }
    // Keep a legible, calm wallpaper on systems without the shader renderer.
    Text {
        anchors.centerIn: parent
        visible: !scene.accelerated && scene.showTitle
        text: "Sequoia Eleven"
        color: scene.tint(scene.titleTone)
        font.family: "Noto Sans"
        font.weight: Font.DemiBold
        font.pixelSize: scene.titlePixelSize
        font.letterSpacing: -scene.titlePixelSize * 0.045
    }
}
