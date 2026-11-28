// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Window
import QtQuick.Controls as C
import QtQuick.Templates as T
import org.kde.kirigami as K

T.ComboBox {
    id: control
    property Theme theme: Theme {}
    required property Item backdropItem
    property real minimumPopupWidth: 0
    implicitWidth: 240
    implicitHeight: Tokens.controlHeight
    padding: 14
    spacing: 8
    leftPadding: padding + (mirrored ? indicator.width + spacing : 0)
    rightPadding: padding + (mirrored ? 0 : indicator.width + spacing)
    hoverEnabled: true
    wheelEnabled: false
    textRole: "name"
    Accessible.name: qsTr("Global theme and saved looks")
    background: Panel {
        theme:control.theme
        radius: height / 2
        tint: control.down ? .75 : control.hovered ? .6 : .35
        emphasized: control.visualFocus || control.popup.visible
        Behavior on color { ColorAnimation { duration: control.theme.duration } }
    }
    contentItem: C.Label {
        text: control.displayText
        font: control.font
        color: control.theme.textColor
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: control.mirrored ? Text.AlignRight : Text.AlignLeft
        elide: Text.ElideRight
    }
    indicator: NativeActionIcon {
        color:control.theme.textColor
        name: control.popup.visible ? "go-up" : "go-down"
        width: 16; height: 16
        x: control.mirrored ? control.padding : control.width - width - control.padding
        y: (control.height - height) / 2
    }
    delegate: C.ItemDelegate {
        id: option
        required property var model
        required property int index
        width: ListView.view.width
        implicitHeight: Tokens.controlHeight
        text: model[control.textRole]
        highlighted: control.highlightedIndex === index
        hoverEnabled: true
        font.weight: control.currentIndex === index ? Font.DemiBold : Font.Normal
        background: MenuHighlight {
            theme: control.theme
            highlighted: option.highlighted
            hovered: option.hovered
            pressed: option.down
            focused: option.visualFocus
            enabled: option.enabled
        }
        contentItem: C.Label {
            text: parent.text
            font: parent.font
            color: control.theme.textColor
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }
    popup: T.Popup {
        id: menu
        objectName: "appearanceThemePopup"
        parent: control
        popupType: T.Popup.Item
        property point anchorPosition: Qt.point(0, 0)
        readonly property real roomBelow: Math.max(0, control.Window.height - anchorPosition.y - control.height - 14)
        readonly property real roomAbove: Math.max(0, anchorPosition.y - 14)
        x: Math.min(0, control.Window.width - anchorPosition.x - width - 8)
        y: roomBelow >= implicitHeight || roomBelow >= roomAbove ? control.height + 6 : -height - 6
        width: Math.max(control.width, Math.min(control.minimumPopupWidth, control.Window.width - 16))
        padding: 8
        topMargin: 0
        bottomMargin: 8
        implicitHeight: Math.min(list.contentHeight + topPadding + bottomPadding,
                                 Math.max(1, Math.min(360, Math.max(roomBelow, roomAbove))))
        focus: true
        closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutsideParent
        onAboutToShow: anchorPosition = control.mapToItem(null, 0, 0)
        onOpened: { anchorPosition = control.mapToItem(null, 0, 0); list.forceActiveFocus(); surface.updateSampleOrigin(); }
        contentItem: ListView {
            id: list
            objectName: "appearanceThemeOptions"
            clip: true
            Keys.forwardTo: [control]
            implicitHeight: contentHeight
            model: control.delegateModel
            currentIndex: control.highlightedIndex
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds
            C.ScrollBar.vertical: C.ScrollBar { policy: C.ScrollBar.AsNeeded }
        }
        background: Item {
            id: surface
            objectName: "appearanceThemePopupSurface"
            property point sampleOrigin: Qt.point(0, 0)
            function updateSampleOrigin() { sampleOrigin = mapToItem(control.backdropItem, 0, 0); }
            Connections {
                target: menu.visible ? surface.Window.window : null
                function onAfterAnimating() { surface.updateSampleOrigin(); }
            }
            ShaderEffectSource {
                id: backdrop
                visible: false
                sourceItem: menu.visible && control.theme.shaderEnabled ? control.backdropItem : null
                live: menu.visible
                hideSource: false
                smooth: true
            }
            ShaderEffect {
                objectName: "appearanceThemePopupGlass"
                anchors.fill: parent
                visible: control.theme.material !== "solid" && control.theme.shaderEnabled
                property var source: backdrop
                property vector2d surfaceSize: Qt.vector2d(width, height)
                property vector2d sceneSize: Qt.vector2d(control.backdropItem.width, control.backdropItem.height)
                property vector4d sceneRect: Qt.vector4d(surface.sampleOrigin.x / sceneSize.x, surface.sampleOrigin.y / sceneSize.y, width / sceneSize.x, height / sceneSize.y)
                property real cornerRadius: 20
                property real refraction: control.theme.material === "glass" ? 1 : 0
                fragmentShader: Qt.resolvedUrl("surface.frag.qsb")
            }
            Panel {
        theme:control.theme
                anchors.fill: parent
                radius: 20
                tint: .45
                color: Qt.alpha(control.theme.windowColor, control.theme.material === "solid" || !control.theme.shaderEnabled ? 1 : .87)
            }
        }
        enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: control.theme.duration } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: control.theme.duration } }
    }
}
