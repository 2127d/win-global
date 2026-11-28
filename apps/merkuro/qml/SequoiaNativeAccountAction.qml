// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.sequoia.components as S

S.ActionPill {
    id: action
    objectName: "sequoiaNativeAccountAction"
    property var nativeButton
    property string buttonText: ""
    property string buttonIcon: ""
    property bool buttonEnabled: true
    property bool defaultButton: false
    property bool buttonCheckable: false
    property bool buttonChecked: false
    property color hostBackgroundColor: "transparent"
    // Paint the native window/card fill in the same scene as the pill. This
    // keeps normal premultiplied blending and matches the exposed corners.
    Rectangle {
        anchors.fill: parent
        z: -2
        color: action.hostBackgroundColor
    }
    text: buttonText
    icon.name: buttonIcon
    enabled: buttonEnabled
    checked: buttonCheckable ? buttonChecked : defaultButton
    onClicked: if (nativeButton) nativeButton.click()
}
