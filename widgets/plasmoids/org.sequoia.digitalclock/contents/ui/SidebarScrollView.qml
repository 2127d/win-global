// SPDX-License-Identifier: MIT
import QtQuick
import org.kde.plasma.components as QQC2

QQC2.ScrollView {
    id: scroll
    readonly property real fadeHeight: Math.min(40, height / 2)
    readonly property real scrollableHeight: contentItem
        ? Math.max(0, contentItem.contentHeight - contentItem.height) : 0
    readonly property real remainingAbove: contentItem
        ? Math.max(0, Math.min(scrollableHeight, contentItem.contentY - contentItem.originY)) : 0
    readonly property real remainingBelow: scrollableHeight - remainingAbove
    readonly property real fadeStrength: Math.min(1, remainingBelow / Math.max(1, fadeHeight))
    readonly property real topFadeStrength: Math.min(1, remainingAbove / Math.max(1, fadeHeight))

    // Fade the actual content to transparency, preserving the Plasma backdrop.
    // The software scene graph cannot render shaders; retain normal scrolling.
    layer.enabled: visible && (fadeStrength > 0 || topFadeStrength > 0) && GraphicsInfo.api !== GraphicsInfo.Software
    layer.effect: ShaderEffect {
        property var source
        property real fadeStart: 1 - scroll.fadeHeight / Math.max(1, height)
        property real fadeStrength: scroll.fadeStrength
        property real topFadeStrength: scroll.topFadeStrength
        fragmentShader: Qt.resolvedUrl("../shaders/scroll-fade.frag.qsb")
    }
}
