// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Templates as T
T.SpinBox {
    id: control
    property Theme theme: Theme {}
    implicitWidth: 170; implicitHeight: 42
    leftPadding: 40; rightPadding: 40
    editable: true; focusPolicy: Qt.StrongFocus
    validator: IntValidator { bottom: Math.min(control.from,control.to); top: Math.max(control.from,control.to) }
    contentItem: TextInput {
        text: control.displayText; font: control.font; color: control.theme.textColor
        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        readOnly: !control.editable; validator: control.validator
        selectionColor: control.theme.accentColor; selectedTextColor: control.theme.windowColor
        selectByMouse: true; inputMethodHints: Qt.ImhFormattedNumbersOnly
        opacity: control.enabled ? 1 : .45
    }
    up.indicator: Item {
        x: control.width-width-8; y: (control.height-height)/2; width: 26; height: 26
        opacity: control.up.enabled ? 1 : .35
        Rectangle { anchors.centerIn: parent; width: 14; height: 2; radius: 1; color: control.theme.textColor }
        Rectangle { anchors.centerIn: parent; width: 2; height: 14; radius: 1; color: control.theme.textColor }
    }
    down.indicator: Item {
        x: 8; y: (control.height-height)/2; width: 26; height: 26
        opacity: control.down.enabled ? 1 : .35
        Rectangle { anchors.centerIn: parent; width: 14; height: 2; radius: 1; color: control.theme.textColor }
    }
    background: Panel { theme: control.theme; radius: height/2; emphasized: control.activeFocus; color: Qt.alpha(control.theme.buttonColor,control.theme.glass ? .5 : 1) }
}
