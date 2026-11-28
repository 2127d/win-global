// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
C.TextField {
    id: control
    property Theme theme: Theme {}
    implicitHeight: 42; implicitWidth: 240
    leftPadding: 16; rightPadding: 16
    color: theme.textColor; placeholderTextColor: theme.mutedColor
    selectionColor: theme.accentColor; selectedTextColor: theme.windowColor
    selectByMouse: true
    background: Panel { theme: control.theme; radius: height/2; emphasized: control.activeFocus; color: Qt.alpha(control.theme.buttonColor,control.theme.glass ? .5 : 1) }
}
