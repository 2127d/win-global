// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import "VolumeIcon.js" as VolumeIcon
import QtQuick.Templates as T

// Native slider interaction and accessibility; the host owns audio routing.
T.Slider {
    id: control
    property Theme theme: Theme {}
    property bool muted: false
    implicitWidth: 320
    implicitHeight: Tokens.controlHeight
    from: 0
    to: 100
    value: 50
    stepSize: 1
    snapMode: T.Slider.SnapAlways
    orientation: Qt.Horizontal
    leftPadding: mirrored ? 16 : 44
    rightPadding: mirrored ? 44 : 16
    topPadding: 8
    bottomPadding: 8
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    wheelEnabled: false
    opacity: enabled ? 1 : .45
    Accessible.name: qsTr("Audio level")
    Keys.onPressed: function(event) {
        if (event.key !== Qt.Key_Home && event.key !== Qt.Key_End) return;
        const target = event.key === Qt.Key_Home ? from : to;
        if (value !== target) { value = target; moved(); }
        event.accepted = true;
    }

    background: Panel {
        theme: control.theme
        radius: height / 2
        color: Qt.alpha(control.theme.buttonColor, control.theme.glass ? .44 : 1)
        emphasized: control.visualFocus
    }
    NativeActionIcon {
        x: control.mirrored ? control.width - width - 16 : 16
        y: (control.height - height) / 2
        width: 18; height: 18
        objectName: "audioSliderIcon"
        name: VolumeIcon.forVolume(control.value, control.muted)
        color: VolumeIcon.color(control.value, control.muted, control.theme.textColor)
    }
    Item {
        id: track
        x: control.leftPadding + control.handle.width / 2
        y: control.topPadding + (control.availableHeight - height) / 2
        width: Math.max(0, control.availableWidth - control.handle.width)
        height: 6
        Rectangle {
            anchors.fill: parent; radius: height / 2
            color: Qt.alpha(control.theme.textColor, .16)
        }
        Panel {
            objectName: "audioSliderLevel"
            theme: control.theme
            x: control.mirrored ? track.width - width : 0
            width: track.width * control.position; height: track.height
            radius: height / 2
            visible: width > 0
            color: Qt.alpha(control.theme.accentColor, control.theme.glass ? .65 : 1)
        }
    }
    handle: Panel {
        objectName: "audioSliderHandle"
        theme: control.theme
        implicitWidth: 28; implicitHeight: 20
        x: control.leftPadding + control.visualPosition * (control.availableWidth - width)
        y: control.topPadding + (control.availableHeight - height) / 2
        radius: height / 2
        color: Qt.alpha(Qt.tint(control.theme.buttonColor, Qt.alpha(control.theme.accentColor, control.pressed ? .28 : .12)), control.theme.glass ? .72 : 1)
        emphasized: control.pressed || control.visualFocus
    }
}
