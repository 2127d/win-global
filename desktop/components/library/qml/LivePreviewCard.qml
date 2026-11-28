// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Templates as T
import QtQuick.Layouts
import QtQuick.Effects

T.AbstractButton {
    id: control
    property Theme theme: Theme {}
    property alias previewComponent: preview.sourceComponent
    readonly property alias previewItem: preview.item
    property bool previewActive: true
    property real previewHeight: 210
    property string caption: ""
    property bool actionsEnabled: true
    property alias actionsButton: actionsButton
    signal actionsRequested()
    implicitWidth: 360; implicitHeight: implicitContentHeight + 20
    padding: 10; checkable: false; autoExclusive: false
    hoverEnabled: true; focusPolicy: Qt.StrongFocus
    Accessible.role: Accessible.RadioButton
    Accessible.checked: checked
    Accessible.description: caption
    background: Panel { theme: control.theme; radius: 20; accent: control.checked; emphasized: control.checked || control.visualFocus; tint: control.hovered ? .65 : .42 }
    contentItem: ColumnLayout {
        spacing: 10; opacity: control.enabled ? 1 : .45
        Item {
            id: previewFrame
            Layout.fillWidth: true; implicitHeight: control.previewHeight
            Rectangle { anchors.fill: parent; radius: 12; color: control.theme.buttonColor }
            Loader {
                id: preview
                anchors.fill: parent; anchors.margins: 6; clip: true
                active: control.previewActive
                layer.enabled: control.theme.shaderEnabled
                layer.effect: MultiEffect { maskEnabled: true; maskSource: previewMask; autoPaddingEnabled: false }
            }
            Rectangle { id: previewMask; width: preview.width; height: preview.height; radius: 8; color: "white"; visible: false; layer.enabled: control.theme.shaderEnabled }
            MouseArea {
                anchors.fill: parent
                onClicked: { control.forceActiveFocus(); control.clicked(); }
                onDoubleClicked: control.doubleClicked()
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            ColumnLayout {
                Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 3
                C.Label { Layout.fillWidth: true; text: control.text; color: control.theme.textColor; font.weight: Font.DemiBold; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                C.Label { Layout.fillWidth: true; visible: text.length>0; text: control.caption; color: control.theme.mutedColor; wrapMode: Text.WordWrap }
            }
            CircleButton { id: actionsButton; theme: control.theme; visible: control.actionsEnabled; implicitWidth: 34; implicitHeight: 34; ellipsis: true; label: qsTr("Preview actions"); onClicked: control.actionsRequested() }
        }
    }
}
