// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import org.kde.kirigami as K
import org.sequoia.components as S

S.SurfaceDialog {
    id: picker
    objectName: "sequoiaAddAccountDialog"
    required property var configuration
    dim: true
    width: Math.min(620, parent ? Math.max(0, parent.width - 32) : 620)
    onOpened: sources.forceActiveFocus()
    contentItem: ListView {
        id: sources
        objectName: "sequoiaAccountSources"
        implicitWidth: 580
        implicitHeight: Math.min(contentHeight, 440)
        clip: true
        spacing: 6
        model: picker.configuration.availableAgents
        boundsBehavior: Flickable.StopAtBounds
        Keys.onShortcutOverride: event => { if (event.key === Qt.Key_Escape) event.accepted = true; }
        Keys.onEscapePressed: event => { event.accepted = true; picker.reject(); }
        Keys.onReturnPressed: if (currentItem && currentItem.enabled) currentItem.clicked()
        Keys.onEnterPressed: if (currentItem && currentItem.enabled) currentItem.clicked()
        C.ScrollBar.vertical: SequoiaGlassScrollBar {}
        delegate: C.ItemDelegate {
            id: sourceRow
            required property int index
            required property string name
            required property string iconName
            required property string description
            width: ListView.view.width - 14
            padding: 14
            text: name
            highlighted: ListView.isCurrentItem && ListView.view.activeFocus
            enabled: picker.configuration.availableAgents.flags(picker.configuration.availableAgents.index(index, 0)) & Qt.ItemIsEnabled
            background: S.MenuHighlight {
                theme: picker.theme
                highlighted: sourceRow.highlighted
                hovered: sourceRow.hovered
                pressed: sourceRow.down
                emphasized: sourceRow.visualFocus
            }
            contentItem: RowLayout {
                spacing: 14
                opacity: sourceRow.enabled ? 1 : .45
                K.Icon { source: sourceRow.iconName; implicitWidth: 32; implicitHeight: 32 }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    C.Label { text: sourceRow.name; color: picker.theme.textColor; wrapMode: Text.Wrap; Layout.fillWidth: true }
                    C.Label { text: sourceRow.description; color: picker.theme.mutedColor; wrapMode: Text.Wrap; Layout.fillWidth: true }
                }
            }
            onClicked: {
                picker.configuration.createNew(index)
                picker.close()
            }
        }
    }
    footer: C.DialogButtonBox {
        padding: 20
        background: Item {}
        alignment: Qt.AlignRight
        Keys.onShortcutOverride: event => { if (event.key === Qt.Key_Escape) event.accepted = true; }
        Keys.onEscapePressed: event => { event.accepted = true; picker.reject(); }
        S.ActionPill {
            objectName: "sequoiaAddAccountClose"
            theme: picker.theme
            text: qsTr("Close")
            icon.name: "dialog-close"
            onClicked: picker.reject()
        }
    }
}
