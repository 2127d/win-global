/*
 *  Copyright 2020 Kpple <info.kpple@gmail.com>
 *
 *  This program is free software; you can redistribute it and/or modify
 *  it under the terms of the GNU General Public License as published by
 *  the Free Software Foundation; either version 2 of the License, or
 *  (at your option) any later version.
 *
 *  This program is distributed in the hope that it will be useful,
 *  but WITHOUT ANY WARRANTY; without even the implied warranty of
 *  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 *  GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License
 *  along with this program; if not, write to the Free Software
 *  Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  2.010-1301, USA.
 */

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

PlasmaComponents3.ItemDelegate {
    id: control
    property string shortcutText: ""
    Layout.fillWidth: true
    implicitHeight: Math.max(28, implicitContentHeight + topPadding + bottomPadding)
    topPadding: 5
    bottomPadding: topPadding
    leftPadding: Kirigami.Units.gridUnit
    rightPadding: Kirigami.Units.gridUnit
    hoverEnabled: true
    background: Item {
        Rectangle {
            readonly property bool dark: Kirigami.Theme.backgroundColor.hslLightness < 0.5
            anchors.fill: parent
            anchors.leftMargin: 5
            anchors.rightMargin: 5
            anchors.topMargin: 1
            anchors.bottomMargin: 1
            visible: control.enabled && (control.hovered || control.visualFocus || control.down || control.highlighted)
            radius: height / 2
            antialiasing: true
            // Keep the reflected edge and fill neutral even with a colored system accent.
            color: Qt.alpha(dark ? "white" : "black", control.down ? 0.21 : dark ? 0.14 : 0.10)
            border.width: control.visualFocus ? 2 : 1
            border.color: Qt.alpha(dark ? "white" : "black", control.visualFocus ? 0.55 : dark ? 0.22 : 0.10)
            Rectangle {
                anchors.fill: parent
                anchors.margins: parent.border.width
                radius: height / 2
                antialiasing: true
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.26) }
                    GradientStop { position: 0.55; color: Qt.rgba(1, 1, 1, 0) }
                    GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0.07) }
                }
            }
        }
    }
    contentItem: RowLayout {
        spacing: Kirigami.Units.largeSpacing
        PlasmaComponents3.Label {
            Layout.fillWidth: true
            text: control.text
            font: control.font
            elide: Text.ElideRight
        }
        PlasmaComponents3.Label {
            visible: text.length > 0
            text: control.shortcutText
            font: control.font
        }
    }
}
