// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Templates as T
import QtQuick.Layouts
import org.kde.kirigami as K

T.Button {
    id: control
    property Theme theme: Theme {}
    readonly property bool glass: theme.glass
    implicitWidth: Math.max(implicitHeight, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(Tokens.controlHeight, implicitContentHeight + topPadding + bottomPadding)
    leftPadding: Tokens.controlPadding
    rightPadding: Tokens.controlPadding
    topPadding: 10
    bottomPadding: 10
    spacing: Tokens.gap
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus

    contentItem: RowLayout {
        spacing: control.text.length ? control.spacing : 0
        opacity: control.enabled ? 1 : .45
        layoutDirection: control.mirrored ? Qt.RightToLeft : Qt.LeftToRight
        NativeActionIcon {
            name: control.icon.name
            visible: control.icon.name.length > 0
            implicitWidth: 16
            implicitHeight: 16
            Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter
            color: control.theme.textColor
        }
        C.Label {
            visible: control.text.length > 0
            text: control.text
            font: control.font
            color: control.theme.textColor
            Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter
        }
    }
    background: K.ShadowedRectangle {
        radius: height / 2
        // Solid/Transparent use an opaque control surface. Glass reveals the
        // window's live compositor backdrop and uses the shared optical rim.
        color: Qt.alpha(Qt.tint(control.theme.buttonColor,
                               Qt.alpha(control.theme.accentColor, control.checked ? (control.down ? .40 : control.hovered ? .32 : .24) : control.down ? .20 : control.hovered ? .10 : 0)),
                        control.glass ? (control.down ? .64 : control.hovered ? .54 : .44) : 1)
        border.width: control.visualFocus ? 2 : 1
        border.color: control.visualFocus ? control.theme.accentColor : control.checked ? Qt.alpha(control.theme.accentColor, .55) : Qt.alpha(control.theme.textColor, control.glass ? .16 : .12)
        shadow.size: control.glass || control.down ? 0 : 4
        shadow.yOffset: 1
        shadow.color: Qt.rgba(0, 0, 0, control.theme.dark ? .18 : .10)
        NativeRim {
            anchors.fill: parent
            radius: parent.radius
            visible: control.glass
        }
        Behavior on color { ColorAnimation { duration: control.theme.duration } }
    }
}
