// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Window
import QtQuick.Controls as C
C.Dialog {
    id: dialog
    property Theme theme: Theme {}
    required property Item backdropItem
    property bool fitContentWidth: false
    property bool frosted: false
    property real frostedBlurRadius: 10
    parent: C.Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(fitContentWidth ? implicitWidth : 640, parent ? Math.max(0,parent.width-32) : Infinity)
    height: parent ? Math.min(implicitHeight,Math.max(0,parent.height-32)) : implicitHeight
    padding: 20; modal: true; focus: true; dim: false; popupType: C.Popup.Item
    closePolicy: C.Popup.CloseOnEscape
    header: C.Label {
        text: dialog.title; color: dialog.theme.textColor; font.bold: true; font.pointSize: 14
        wrapMode: Text.WordWrap; leftPadding: 20; rightPadding: 20; topPadding: 20
    }
    background: MaterialSurface {
        id: surface
        objectName: dialog.objectName + "Surface"
        frosted: dialog.frosted
        frostedBlurRadius: dialog.frostedBlurRadius
        theme: dialog.theme
        backdropItem: dialog.visible ? dialog.backdropItem : null
        radius: 24
        Connections { target: dialog.visible ? surface.Window.window : null; function onAfterAnimating() { surface.updateOrigin(); } }
    }
}
