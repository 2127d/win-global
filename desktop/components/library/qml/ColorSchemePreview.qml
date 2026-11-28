// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
Rectangle {
    id: preview
    property Theme theme: Theme {}
    // Callers supply the scheme's actual (and optionally accent-tinted) colors.
    property var colors: ({window:theme.windowColor,windowText:theme.textColor,base:theme.buttonColor,
        button:theme.buttonColor,buttonText:theme.textColor,text:theme.textColor,
        disabledText:theme.mutedColor,highlight:theme.accentColor,highlightedText:"white",
        link:theme.accentColor,visited:"#9b59b6",titleBackground:theme.buttonColor,titleForeground:theme.textColor})
    implicitWidth: 320; implicitHeight: 210
    radius: 12
    color: colors.window
    ColumnLayout {
        anchors.fill: parent; spacing: 6
        Rectangle {
            Layout.fillWidth: true; implicitHeight: 28; radius: 12; color: preview.colors.titleBackground
            C.Label { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: qsTr("Window Title"); color: preview.colors.titleForeground; elide: Text.ElideRight }
        }
        RowLayout {
            Layout.fillWidth: true; Layout.leftMargin: 10; Layout.rightMargin: 10
            C.Label { Layout.fillWidth: true; text: qsTr("Window text"); color: preview.colors.windowText; elide: Text.ElideRight }
            Rectangle {
                implicitWidth: 80; implicitHeight: 30; radius: 15; color: preview.colors.button
                border.color: Qt.alpha(preview.colors.buttonText,.2)
                C.Label { anchors.centerIn: parent; text: qsTr("Button"); color: preview.colors.buttonText }
            }
        }
        Rectangle {
            Layout.fillWidth: true; Layout.fillHeight: true; Layout.margins: 8; radius: 8
            color: preview.colors.base; border.color: Qt.alpha(preview.colors.text,.25)
            Column {
                anchors.fill: parent; anchors.margins: 4
                Repeater {
                    model: [qsTr("Normal text"),qsTr("Highlighted text"),qsTr("Disabled text")]
                    Rectangle {
                        required property int index
                        required property string modelData
                        width: parent.width; height: (parent.height)/3; radius: 4
                        color: index===1 ? preview.colors.highlight : "transparent"
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6; spacing: 6
                            C.Label { Layout.fillWidth: true; text: modelData; elide: Text.ElideRight; color: index===1 ? preview.colors.highlightedText : index===2 ? preview.colors.disabledText : preview.colors.text }
                            C.Label { text: qsTr("link"); font.underline: true; color: index===1 ? (preview.colors.highlightLink || preview.colors.link) : preview.colors.link }
                            C.Label { text: qsTr("visited"); font.underline: true; color: index===1 ? (preview.colors.highlightVisited || preview.colors.visited) : preview.colors.visited }
                        }
                    }
                }
            }
        }
    }
}
