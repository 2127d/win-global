// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
CircleButton {
    id: swatch
    property color color: "#3daee9"
    label: String(color)
    Accessible.role: Accessible.RadioButton
    Accessible.checked: checked
    contentItem: Item {
        Rectangle {
            anchors.centerIn: parent; width: 26; height: 26; radius: 13
            color: swatch.color
            border.width: 1; border.color: Qt.alpha(swatch.theme.textColor,.25)
        }
        C.Label {
            anchors.centerIn: parent; visible: swatch.checked
            text: "✓"; font.bold: true
            color: swatch.color.hslLightness > .6 ? "#202124" : "white"
        }
    }
}
