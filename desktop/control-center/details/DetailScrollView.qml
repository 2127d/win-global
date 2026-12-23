// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Effects
import org.kde.plasma.components as PC

PC.ScrollView {
    id: scroll

    // ListView includes its header in contentHeight, but not its scroll margins.
    readonly property Flickable viewport: contentItem as Flickable
    readonly property real paddedContentHeight: viewport
        ? viewport.contentHeight + viewport.topMargin + viewport.bottomMargin : 0
    readonly property real scrollRange: viewport ? Math.max(0, paddedContentHeight - viewport.height) : 0
    readonly property real offset: viewport
        ? Math.max(0, Math.min(scrollRange, viewport.contentY - viewport.originY + viewport.topMargin)) : 0
    readonly property real fadeHeight: Math.max(1, Math.min(24, availableHeight / 3))
    // Qt's positionViewAtBeginning/End can leave just the empty margin offscreen.
    readonly property real topFade: viewport ? Math.min(1, Math.max(0, offset - viewport.topMargin) / fadeHeight) : 0
    readonly property real bottomFade: viewport
        ? Math.min(1, Math.max(0, scrollRange - offset - viewport.bottomMargin) / fadeHeight) : 0
    readonly property bool fadeEnabled: visible && (topFade > 0 || bottomFade > 0)
        && GraphicsInfo.api !== GraphicsInfo.Software

    // Keep scrollbars and fixed actions outside the mask. Restore any clipping
    // layer the page already uses when its content fits again.
    readonly property Binding fadeLayer: Binding {
        target: scroll.viewport?.layer ?? null
        property: "enabled"
        when: scroll.fadeEnabled
        value: true
    }
    readonly property Binding fadeEffect: Binding {
        target: scroll.viewport?.layer ?? null
        property: "effect"
        when: scroll.fadeEnabled
        value: Component {
            MultiEffect {
                autoPaddingEnabled: false
                maskEnabled: true
                maskSource: edgeMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
                Rectangle {
                    id: edgeMask
                    anchors.fill: parent
                    visible: false
                    layer.enabled: true
                    readonly property real fade: scroll.fadeHeight / Math.max(1, height)
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 1 - scroll.topFade) }
                        GradientStop { position: edgeMask.fade; color: "white" }
                        GradientStop { position: 1 - edgeMask.fade; color: "white" }
                        GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 1 - scroll.bottomFade) }
                    }
                }
            }
        }
    }
}
