// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import org.kde.kirigami as K
C.TextField {
    id: control
    property Theme theme: Theme {}
    implicitHeight: Tokens.controlHeight
    leftPadding: 36; rightPadding: Tokens.controlPadding
    color: theme.textColor; placeholderTextColor: theme.mutedColor
    selectionColor: theme.accentColor
    placeholderText: qsTr("Search…")
    Accessible.name: placeholderText
    background: Panel { theme: control.theme; radius: height/2; tint: .3; emphasized: control.activeFocus }
    NativeActionIcon {
            x: 12; anchors.verticalCenter: parent.verticalCenter; name: Icons.search; width: 16; height: 16; color: control.theme.mutedColor }
}
