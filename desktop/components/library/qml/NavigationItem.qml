// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Templates as T
import QtQuick.Layouts

// Page selection belongs to the host; clicking emits the native clicked signal.
T.ItemDelegate {
    id: control
    property Theme theme: Theme {}
    property string description: ""
    implicitHeight: Tokens.controlHeight
    implicitWidth: 210
    padding: Tokens.gap
    leftPadding: padding; rightPadding: padding
    topPadding: padding; bottomPadding: padding
    leftInset: 0; rightInset: 0; topInset: 0; bottomInset: 0
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: text
    Accessible.description: description

    background: PillHighlight {
        theme: control.theme
        highlighted: control.highlighted
        hovered: control.hovered
        focused: control.activeFocus
        // Preserve navigation's inactive hover color and disabled selection.
        visible: true
        color: control.highlighted ? Qt.alpha(control.theme.accentColor, .20) : Qt.alpha(control.theme.windowColor, .30)
        emphasized: control.activeFocus
        opacity: control.highlighted || control.hovered || control.activeFocus ? (control.enabled ? 1 : .45) : 0
    }
    contentItem: RowLayout {
        spacing: 10
        layoutDirection: control.mirrored ? Qt.RightToLeft : Qt.LeftToRight
        FullIcons {
            Layout.alignment: Qt.AlignVCenter
            theme: control.theme
            source: control.icon.name.length ? control.icon.name : control.icon.source
            visible: String(source).length > 0
            selected: control.highlighted
            hovered: control.hovered
        }
        C.Label {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            text: control.text
            font: control.font
            color: control.theme.textColor
            opacity: control.enabled ? 1 : .45
            elide: Text.ElideRight
        }
    }
    C.ToolTip.visible: description.length > 0 && (hovered || visualFocus)
    C.ToolTip.text: description
    C.ToolTip.delay: 500
}
