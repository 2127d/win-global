// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Templates as T
import QtQuick.Layouts
T.AbstractButton {
    id: control
    property Theme theme: Theme {}
    property url previewSource
    property url secondaryPreviewSource
    property string caption: ""
    property bool changeEnabled: true
    property bool wrapTitle: false
    property alias changeButton: changeButton
    signal changeRequested()
    implicitWidth: 220; implicitHeight: implicitContentHeight + 20
    padding: 10; checkable: true; autoExclusive: true; hoverEnabled: true; focusPolicy: Qt.StrongFocus
    Accessible.role: Accessible.RadioButton
    Accessible.checked: checked
    Accessible.description: caption
    background: Panel { theme: control.theme; radius: 20; accent: control.checked; emphasized: control.checked || control.visualFocus; tint: control.hovered ? .65 : .42 }
    contentItem: ColumnLayout {
        spacing: 10; opacity: control.enabled ? 1 : .45
        RoundedPreview {
            objectName: "themeCardRoundedPreview"
            Layout.fillWidth: true; implicitHeight: width / 1.6
            theme: control.theme; source: control.previewSource; secondarySource: control.secondaryPreviewSource
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 6
            ColumnLayout {
                Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 3
                C.Label { Layout.fillWidth: true; text: control.text; color: control.theme.textColor; font.weight: Font.DemiBold; wrapMode: control.wrapTitle ? Text.WordWrap : Text.NoWrap; maximumLineCount: control.wrapTitle ? 2 : 1; elide: Text.ElideRight }
                C.Label { Layout.fillWidth: true; text: control.caption; color: control.theme.mutedColor; font.pixelSize: 12; elide: Text.ElideRight; visible: text.length > 0 }
            }
            CircleButton {
                id: changeButton
                theme: control.theme; visible: control.changeEnabled
                label: qsTr("Change theme"); icon.name: "go-down"
                implicitWidth: 34; implicitHeight: 34
                onClicked: control.changeRequested()
            }
        }
    }
}
