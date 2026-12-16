// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

QQC2.Slider {
    id: slider

    // Keep input geometry fixed while the optical handle expands on press.
    readonly property bool dark: Kirigami.Theme.backgroundColor.hslLightness < 0.5
    readonly property color accent: enabled ? (dark ? "#3297ff" : "#087aff") : Kirigami.Theme.disabledTextColor
    property real lens: pressed ? 1 : 0
    Behavior on lens { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
    property int wheelStep: 0
    implicitHeight: horizontal ? 32 : 128
    implicitWidth: horizontal ? 180 : 54
    from: 0
    to: 100
    stepSize: 1
    padding: 0
    wheelEnabled: false
    WheelHandler {
        enabled: slider.enabled && slider.wheelStep > 0
        acceptedButtons: Qt.NoButton
        property int remainder: 0
        onWheel: event => {
            remainder += (event.angleDelta.y || -event.angleDelta.x) * (event.inverted ? -1 : 1);
            const steps = Math.trunc(remainder / 120);
            if (steps) {
                remainder -= steps * 120;
                slider.value = Math.max(slider.from, Math.min(slider.to, slider.value + steps * slider.wheelStep));
                slider.moved();
            }
        }
    }

    background: Item {
        id: rail
        x: slider.leftPadding
        y: slider.topPadding
        width: slider.availableWidth
        height: slider.availableHeight

        Rectangle {
            id: track
            objectName: "levelTrack"
            anchors.centerIn: parent
            width: slider.horizontal ? parent.width : 7
            height: slider.horizontal ? 7 : parent.height
            radius: 3.5
            antialiasing: true
            color: slider.dark ? "#36ffffff" : "#30062645"

            Rectangle {
                readonly property real extent: slider.horizontal ? thumb.width / 2 + slider.position * (track.width - thumb.width)
                                                                 : thumb.height / 2 + slider.position * (track.height - thumb.height)
                width: slider.horizontal ? extent : track.width
                height: slider.horizontal ? track.height : extent
                x: slider.horizontal && slider.mirrored ? track.width - width : 0
                y: slider.horizontal ? 0 : track.height - height
                radius: track.radius
                color: slider.accent
                antialiasing: true
            }
        }
    }

    handle: Item {
        id: thumb
        width: slider.horizontal ? 24 : 18
        height: slider.horizontal ? 18 : 24
        x: slider.horizontal ? slider.leftPadding + slider.visualPosition * (slider.availableWidth - width) : (slider.width - width) / 2
        y: slider.horizontal ? (slider.height - height) / 2 : slider.topPadding + (1 - slider.position) * (slider.availableHeight - height)

        Kirigami.ShadowedRectangle {
            id: face
            anchors.centerIn: parent
            width: thumb.width + slider.lens * (slider.horizontal ? 6 : 4)
            height: thumb.height + slider.lens * (slider.horizontal ? 4 : 6)
            radius: Math.min(width, height) / 2
            antialiasing: true
            color: Qt.rgba(1, 1, 1, 1 - slider.lens * 0.78)
            shadow.size: 4 + slider.lens * 2
            shadow.yOffset: 1
            shadow.color: "#45001430"

            // Sample only the rail beneath the grip, never the screen or the
            // whole popup. A translucent face works on Qt's software renderer.
            Loader {
                anchors.fill: parent
                active: slider.lens > 0 && GraphicsInfo.api !== GraphicsInfo.Software
                opacity: slider.lens
                sourceComponent: ShaderEffect {
                    property vector2d size: Qt.vector2d(width, height)
                    property variant source: ShaderEffectSource {
                        sourceItem: rail
                        sourceRect: Qt.rect(thumb.x - rail.x + (thumb.width - face.width) / 2,
                                            thumb.y - rail.y + (thumb.height - face.height) / 2,
                                            face.width, face.height)
                        smooth: true
                    }
                    fragmentShader: "level-lens.frag.qsb"
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: face.radius
                antialiasing: true
                gradient: Gradient {
                    GradientStop { position: 0; color: "#73ffffff" }
                    GradientStop { position: 0.5; color: "#00ffffff" }
                    GradientStop { position: 1; color: "#11043564" }
                }
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.46 + 0.28 * slider.lens)
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: -3
                radius: face.radius + 3
                visible: slider.visualFocus
                color: "transparent"
                border.width: 2
                border.color: Kirigami.Theme.highlightColor
            }
        }
    }
}
