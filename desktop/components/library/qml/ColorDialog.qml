// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Window
import QtQuick.Effects
import QtQuick.Controls as C
import QtQuick.Layouts

C.Dialog {
    id: dialog
    property string namePrefix: "colorDialog"
    required property Item backdropItem
    readonly property alias scrollViewport: scroll.contentItem
    property color selectedColor: "#3daee9"
    property Theme theme: Theme {}
    property real hue: 0
    property real saturation: 0
    property real brightness: 0
    property bool updatingColor: false
    readonly property bool validColor: hexInput.acceptableInput
    parent: C.Overlay.overlay
    anchors.centerIn: parent
    width: parent ? Math.min(440, Math.max(0,parent.width - 32)) : 440
    height: parent ? Math.min(implicitHeight, Math.max(0,parent.height - 32)) : implicitHeight
    padding: 20
    modal: true
    dim: false
    popupType: C.Popup.Item
    closePolicy: C.Popup.CloseOnEscape
    title: qsTr("Choose color")

    function syncColor() {
        if (selectedColor.hsvHue >= 0) hue = selectedColor.hsvHue;
        saturation = selectedColor.hsvSaturation;
        brightness = selectedColor.hsvValue;
        hexInput.text = String(selectedColor).toUpperCase();
    }
    function updateColor() {
        updatingColor = true;
        selectedColor = Qt.hsva(hue, saturation, brightness, 1);
        hexInput.text = String(selectedColor).toUpperCase();
        updatingColor = false;
    }
    function chooseColor(color) { selectedColor = color; syncColor(); }
    onSelectedColorChanged: if (!updatingColor) syncColor()
    onAboutToShow: syncColor()
    onOpened: { surface.updateOrigin(); spectrum.forceActiveFocus(); }

    background: Item {
        id: surface
        objectName: dialog.namePrefix + "Surface"
        readonly property real radius: 24
        property point sampleOrigin: Qt.point(0, 0)
        function updateOrigin() { sampleOrigin = mapToItem(dialog.backdropItem, 0, 0); }
        Connections {
            target: dialog.visible ? surface.Window.window : null
            function onAfterAnimating() { surface.updateOrigin(); }
        }
        ShaderEffectSource {
            id: backdrop
            visible: false
            sourceItem: dialog.visible && dialog.theme.translucent && dialog.theme.shaderEnabled ? dialog.backdropItem : null
            sourceRect: Qt.rect(surface.sampleOrigin.x, surface.sampleOrigin.y, surface.width, surface.height)
            live: dialog.visible; hideSource: false; smooth: true
        }
        Rectangle {
            id: roundedMask
            anchors.fill: parent; radius: surface.radius
            color: "white"; layer.enabled: true; visible: false
        }
        MultiEffect {
            objectName: dialog.namePrefix + "Blur"
            anchors.fill: parent
            source: backdrop
            visible: dialog.theme.translucent && dialog.theme.shaderEnabled
            autoPaddingEnabled: false
            blurEnabled: true; blurMax: 32; blur: .8
            maskEnabled: true; maskSource: roundedMask
        }
        Panel {
            anchors.fill: parent
            theme: dialog.theme; radius: surface.radius
            color: Qt.alpha(dialog.theme.windowColor, dialog.theme.translucent && dialog.theme.shaderEnabled ? .84 : 1)
        }
    }
    header: C.Label {
        text: dialog.title
        color: dialog.theme.textColor
        font.bold: true; font.pointSize: 13
        leftPadding: 20; rightPadding: 20; topPadding: 20; bottomPadding: 0
    }
    contentItem: C.ScrollView {
        id: scroll
        implicitHeight: contents.implicitHeight
        contentWidth: availableWidth
        clip: true
        C.ScrollBar.horizontal.policy: C.ScrollBar.AlwaysOff
        ColumnLayout {
            id: contents
            width: scroll.availableWidth
            spacing: 12
            C.Control {
                id: spectrum
                objectName: dialog.namePrefix + "Spectrum"
                Layout.fillWidth: true
                implicitHeight: 164
                focusPolicy: Qt.StrongFocus
                Accessible.name: qsTr("Color saturation and brightness")
                Accessible.description: qsTr("Use Left and Right to adjust saturation, Up and Down to adjust brightness.")
                function pick(x, y) {
                    dialog.saturation = Math.max(0, Math.min(1, x / width));
                    dialog.brightness = 1 - Math.max(0, Math.min(1, y / height));
                    dialog.updateColor();
                }
                Keys.onPressed: function(event) {
                    const step = event.modifiers & Qt.ShiftModifier ? .1 : .01;
                    if (event.key === Qt.Key_Left) dialog.saturation = Math.max(0, dialog.saturation - step);
                    else if (event.key === Qt.Key_Right) dialog.saturation = Math.min(1, dialog.saturation + step);
                    else if (event.key === Qt.Key_Up) dialog.brightness = Math.min(1, dialog.brightness + step);
                    else if (event.key === Qt.Key_Down) dialog.brightness = Math.max(0, dialog.brightness - step);
                    else return;
                    dialog.updateColor(); event.accepted = true;
                }
                background: Rectangle {
                    radius: 16
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "white" }
                        GradientStop { position: 1; color: Qt.hsva(dialog.hue, 1, 1, 1) }
                    }
                    Rectangle {
                        anchors.fill: parent; radius: parent.radius
                        gradient: Gradient {
                            GradientStop { position: 0; color: "transparent" }
                            GradientStop { position: 1; color: "black" }
                        }
                        border.width: spectrum.visualFocus ? 2 : 1
                        border.color: spectrum.visualFocus ? dialog.theme.accentColor : Qt.alpha(dialog.theme.textColor, .25)
                    }
                }
                Rectangle {
                    x: Math.max(2, Math.min(parent.width - width - 2, dialog.saturation * parent.width - width / 2))
                    y: Math.max(2, Math.min(parent.height - height - 2, (1 - dialog.brightness) * parent.height - height / 2))
                    width: 18; height: 18; radius: 9; color: dialog.selectedColor
                    border.width: 2; border.color: "white"
                    Rectangle { anchors.fill: parent; anchors.margins: -1; radius: width / 2; color: "transparent"; border.color: "#80000000" }
                }
                MouseArea {
                    anchors.fill: parent
                    onPressed: function(mouse) { spectrum.forceActiveFocus(); spectrum.pick(mouse.x, mouse.y); }
                    onPositionChanged: function(mouse) { if (pressed) spectrum.pick(mouse.x, mouse.y); }
                }
            }
            C.Slider {
                id: hueSlider
                objectName: dialog.namePrefix + "Hue"
                Layout.fillWidth: true
                from: 0; to: 1; value: dialog.hue
                implicitHeight: 30; leftPadding: 10; rightPadding: 10
                stepSize: .001; focusPolicy: Qt.StrongFocus
                Accessible.name: qsTr("Hue")
                onMoved: { dialog.hue = value; dialog.updateColor(); }
                background: Rectangle {
                    x: hueSlider.leftPadding; y: (hueSlider.height - height) / 2
                    width: hueSlider.availableWidth; height: 14; radius: 7
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#ff0000" }
                        GradientStop { position: 1/6; color: "#ffff00" }
                        GradientStop { position: 2/6; color: "#00ff00" }
                        GradientStop { position: 3/6; color: "#00ffff" }
                        GradientStop { position: 4/6; color: "#0000ff" }
                        GradientStop { position: 5/6; color: "#ff00ff" }
                        GradientStop { position: 1; color: "#ff0000" }
                    }
                }
                handle: Panel {
                    theme: dialog.theme
                    implicitWidth: 22; implicitHeight: 22; radius: 11
                    x: hueSlider.leftPadding + hueSlider.visualPosition * hueSlider.availableWidth - width / 2
                    y: (hueSlider.height - height) / 2
                    color: Qt.hsva(dialog.hue, 1, 1, 1)
                    border.width: 2; border.color: hueSlider.visualFocus ? dialog.theme.accentColor : "white"
                }
            }
            RowLayout {
                spacing: 12
                Rectangle {
                    objectName: dialog.namePrefix + "Sample"
                    implicitWidth: 42; implicitHeight: 42; radius: 21
                    color: dialog.selectedColor
                    border.width: 1; border.color: Qt.alpha(dialog.theme.textColor, .3)
                }
                C.Label { text: qsTr("Hex"); color: dialog.theme.textColor }
                C.TextField {
                    id: hexInput
                    objectName: dialog.namePrefix + "Hex"
                    Layout.fillWidth: true; implicitHeight: 42
                    leftPadding: 14; rightPadding: 14
                    color: dialog.theme.textColor
                    selectByMouse: true
                    validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
                    Accessible.name: qsTr("Hex color")
                    onTextEdited: if (acceptableInput) dialog.chooseColor(text)
                    background: Panel {
                        theme: dialog.theme; radius: height / 2
                        color: Qt.alpha(dialog.theme.buttonColor, dialog.theme.glass ? .5 : 1)
                        emphasized: hexInput.activeFocus
                    }
                }
            }
            C.Label { text: qsTr("Color options"); color: dialog.theme.textColor; font.bold: true }
            GridLayout {
                Layout.alignment: Qt.AlignHCenter
                columns: 6; columnSpacing: 12; rowSpacing: 8
                Repeater {
                    model: ["#3daee9", "#9b59b6", "#e56b9f", "#da4453", "#f47750", "#fdbc4b",
                            "#27ae60", "#1abc9c", "#7f8c8d", "#ffffff", "#303135", "#000000"]
                    CircleButton {
                        id: option
                        required property string modelData
                        objectName: dialog.namePrefix + "Option-" + modelData.slice(1)
                        theme: dialog.theme
                        label: modelData
                        checked: String(dialog.selectedColor).toLowerCase() === modelData
                        contentItem: Item {
                            Rectangle {
                                anchors.centerIn: parent
                                width: 28; height: 28; radius: 14
                                color: option.modelData
                                border.width: 1; border.color: Qt.alpha(dialog.theme.textColor, .3)
                            }
                            C.Label {
                                anchors.centerIn: parent; visible: option.checked
                                text: "✓"; font.bold: true
                                color: dialog.selectedColor.hslLightness > .6 ? "#202124" : "white"
                            }
                        }
                        onClicked: dialog.chooseColor(modelData)
                    }
                }
            }
        }
    }
    footer: RowLayout {
        spacing: 8
        Item { Layout.fillWidth: true }
        ActionPill {
            objectName: dialog.namePrefix + "Cancel"
            theme: dialog.theme; text: qsTr("Cancel")
            Layout.bottomMargin: 20; Layout.topMargin: 4
            onClicked: dialog.reject()
        }
        ActionPill {
            objectName: dialog.namePrefix + "Apply"
            theme: dialog.theme; text: qsTr("Use color")
            enabled: dialog.validColor
            Layout.rightMargin: 20; Layout.bottomMargin: 20; Layout.topMargin: 4
            onClicked: dialog.accept()
        }
    }
}
