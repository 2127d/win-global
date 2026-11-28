// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts

Panel {
    id: tile
    required property var spec
    required property Item backdropItem
    signal edited(var value)
    signal actionRequested()
    readonly property bool editable: spec.enabled !== false && spec.readOnly !== true
    implicitWidth: 180
    implicitHeight: body.implicitHeight + 2 * Tokens.panelPadding
    radius: Tokens.tileRadius
    opacity: spec.enabled === false ? .5 : 1
    followMaterial: false
    tint: theme.glass ? .72 : 1
    emphasized: activeFocus
    ColumnLayout {
        id: body
        anchors.fill: parent
        anchors.margins: Tokens.panelPadding
        spacing: 6
        C.Label {
            Layout.fillWidth: true
            text: tile.spec.label
            color: tile.theme.textColor
            font.weight: Font.DemiBold
            wrapMode: Text.WordWrap
        }
        Loader {
            id: editor
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            sourceComponent: tile.spec.type === "choice" ? choiceEditor
                : tile.spec.type === "toggle" ? toggleEditor
                : tile.spec.type === "range" ? rangeEditor
                : tile.spec.type === "color" ? colorEditor
                : tile.spec.type === "action" ? actionEditor : unsupportedEditor
        }
        C.Label {
            Layout.fillWidth: true
            visible: text.length > 0
            text: tile.spec.description || ""
            color: tile.theme.mutedColor
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }
        Item { Layout.fillHeight: true }
    }
    Component {
        id: choiceEditor
        ThemeSelector {
            objectName: "setting-" + tile.spec.key
            theme: tile.theme
            backdropItem: tile.backdropItem
            minimumPopupWidth: 240
            model: tile.spec.options || []
            enabled: tile.editable
            Accessible.name: tile.spec.label
            Accessible.description: tile.spec.description || ""
            currentIndex: model.findIndex(function(option) { return option.value === tile.spec.value; })
            onActivated: function(index) { tile.edited(model[index].value); }
        }
    }
    Component {
        id: toggleEditor
        C.Switch {
            id: toggle
            objectName: "setting-" + tile.spec.key
            enabled: tile.editable
            checked: !!tile.spec.value
            implicitHeight: Tokens.controlHeight
            Accessible.name: tile.spec.label
            Accessible.description: tile.spec.description || ""
            onToggled: tile.edited(checked)
            indicator: Rectangle {
                x: 0; y: (toggle.height - height) / 2
                width: 46; height: 28; radius: 14
                color: toggle.checked ? tile.theme.accentColor : tile.theme.buttonColor
                border.width: toggle.visualFocus ? 2 : 1
                border.color: toggle.visualFocus ? tile.theme.accentColor : Qt.alpha(tile.theme.textColor, .3)
                Rectangle {
                    width: 20; height: 20; radius: 10; y: 4
                    x: toggle.checked ? 22 : 4
                    color: toggle.checked ? tile.theme.windowColor : tile.theme.textColor
                    Behavior on x { NumberAnimation { duration: tile.theme.duration } }
                }
            }
            contentItem: C.Label {
                leftPadding: 54; text: toggle.checked ? qsTr("On") : qsTr("Off")
                color: tile.theme.textColor; verticalAlignment: Text.AlignVCenter
            }
        }
    }
    Component {
        id: rangeEditor
        ColumnLayout {
            spacing: 0
            C.Slider {
                id: slider
                objectName: "setting-" + tile.spec.key
                Layout.fillWidth: true
                enabled: tile.editable
                from: tile.spec.minimum === undefined ? 0 : tile.spec.minimum
                to: tile.spec.maximum === undefined ? 100 : tile.spec.maximum
                stepSize: tile.spec.step === undefined ? 1 : tile.spec.step
                value: Number(tile.spec.value)
                implicitHeight: Tokens.controlHeight
                Accessible.name: tile.spec.label
                Accessible.description: tile.spec.description || ""
                onMoved: tile.edited(value)
                background: Rectangle {
                    x: slider.leftPadding; y: (slider.height - height) / 2
                    width: slider.availableWidth; height: 4; radius: 2
                    color: Qt.alpha(tile.theme.textColor, .18)
                    Rectangle { width: slider.position * parent.width; height: parent.height; radius: 2; color: tile.theme.accentColor }
                }
                handle: Rectangle {
                    x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                    y: (slider.height - height) / 2
                    width: 22; height: 22; radius: 11
                    color: tile.theme.accentColor
                    border.width: slider.visualFocus ? 2 : 0
                    border.color: tile.theme.textColor
                }
            }
            C.Label { text: Number(tile.spec.value).toLocaleString(Qt.locale(), 'f', tile.spec.decimals || 0) + (tile.spec.suffix || ""); color: tile.theme.mutedColor }
        }
    }
    Component {
        id: colorEditor
        C.TextField {
            id: colorInput
            objectName: "setting-" + tile.spec.key
            implicitHeight: Tokens.controlHeight
            enabled: tile.spec.enabled !== false
            readOnly: !tile.editable
            text: tile.spec.value || "#000000"
            selectByMouse: true
            leftPadding: 36; rightPadding: 10
            color: tile.theme.textColor
            selectionColor: tile.theme.accentColor
            selectedTextColor: tile.theme.windowColor
            Accessible.name: tile.spec.label
            Accessible.description: qsTr("Hex color, for example #0055ff. Press Enter to confirm.")
            validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
            onEditingFinished: {
                if (tile.editable && acceptableInput) tile.edited(text.toLowerCase());
                text = Qt.binding(function() { return tile.spec.value || "#000000"; });
            }
            onActiveFocusChanged: {
                if (!activeFocus && !acceptableInput)
                    text = Qt.binding(function() { return tile.spec.value || "#000000"; });
            }
            Keys.onEscapePressed: text = Qt.binding(function() { return tile.spec.value || "#000000"; })
            background: Panel { theme: tile.theme; radius: height / 2; emphasized: colorInput.activeFocus }
            Rectangle {
                x: 10; y: (parent.height - height) / 2; width: 18; height: 18; radius: 9
                color: colorInput.acceptableInput ? colorInput.text : tile.spec.value
                border.width: 1; border.color: Qt.alpha(tile.theme.textColor, .3)
            }
        }
    }
    Component {
        id: actionEditor
        ActionPill {
            objectName: "setting-" + tile.spec.key
            theme: tile.theme
            enabled: tile.editable
            text: tile.spec.actionText || qsTr("Open")
            Accessible.name: tile.spec.label
            onClicked: tile.actionRequested()
        }
    }
    Component {
        id: unsupportedEditor
        C.Label { text: qsTr("Unsupported setting type"); color: tile.theme.mutedColor; wrapMode: Text.WordWrap }
    }
}
