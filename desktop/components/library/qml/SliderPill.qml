// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Templates as T
T.Slider {
    id: control
    property Theme theme: Theme {}
    property bool showTicks: false
    implicitWidth: 320; implicitHeight: Tokens.controlHeight
    leftPadding: 18; rightPadding: 18; topPadding: 10; bottomPadding: 10
    hoverEnabled: true; focusPolicy: Qt.StrongFocus; wheelEnabled: false
    opacity: enabled ? 1 : .45
    Keys.onPressed: function(event) {
        if (event.key !== Qt.Key_Home && event.key !== Qt.Key_End) return;
        value = event.key === Qt.Key_Home ? from : to; moved(); event.accepted = true;
    }
    background: Panel { theme: control.theme; radius: height / 2; emphasized: control.visualFocus; color: Qt.alpha(control.theme.buttonColor, control.theme.glass ? .44 : 1) }
    Rectangle {
        x: control.leftPadding + control.handle.width / 2; y: (control.height - height) / 2
        width: control.availableWidth - control.handle.width; height: 6; radius: 3
        color: Qt.alpha(control.theme.textColor, .16)
        Rectangle { width: parent.width * control.position; height: parent.height; radius: 3; color: Qt.alpha(control.theme.accentColor, control.theme.glass ? .75 : 1); anchors.right: control.mirrored ? parent.right : undefined }
        Repeater {
            model: control.showTicks && control.stepSize > 0 ? Math.floor((control.to-control.from)/control.stepSize)+1 : 0
            Rectangle { required property int index; width: 2; height: 10; radius: 1; x: index * parent.width / Math.max(1,(control.to-control.from)/control.stepSize)-1; y: -2; color: Qt.alpha(control.theme.textColor,.3) }
        }
    }
    handle: Panel {
        theme: control.theme
        implicitWidth: 26; implicitHeight: 22; radius: height / 2
        x: control.leftPadding + control.visualPosition * (control.availableWidth - width)
        y: (control.height-height)/2
        color: Qt.alpha(control.theme.buttonColor, control.theme.glass ? .8 : 1)
        emphasized: control.pressed || control.visualFocus
    }
}
