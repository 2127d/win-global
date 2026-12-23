// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC

ColumnLayout {
    id: card
    required property color secondaryTextColor
    required property var batteries
    property bool pluggedIn: false
    property int remainingTime: 0
    property int chargeStopThreshold: 0
    // Count present devices, not empty battery bays or layout visibility.
    readonly property var devices: grid.children.filter(item => item.present)
    readonly property int deviceCount: devices.length
    spacing: 12
    PC.Label {
        text: qsTr("Batteries")
        font: Kirigami.Theme.smallFont
        color: card.secondaryTextColor
    }
    GridLayout {
        id: grid
        objectName: "powerBatteryGrid"
        Layout.fillWidth: true
        readonly property int capacity: Math.max(1, Math.min(4,
            Math.floor((width + columnSpacing) / (Math.max(82, Kirigami.Units.gridUnit * 4.5) + columnSpacing))))
        // Balance additional rows instead of stranding a fifth device.
        columns: card.deviceCount ? Math.ceil(card.deviceCount / Math.ceil(card.deviceCount / capacity)) : 1
        columnSpacing: 8
        rowSpacing: 16
        Repeater {
            model: card.batteries
            delegate: BatteryGauge {
                required property var model
                required property int index
                objectName: "batteryGauge:" + index
                device: model.Percent !== undefined ? model : model.modelData
                single: card.deviceCount === 1
                pluggedIn: card.pluggedIn
                remainingTime: card.remainingTime
                chargeStopThreshold: card.chargeStopThreshold
                secondaryColor: card.secondaryTextColor
                visible: present
                Layout.alignment: Qt.AlignTop
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.minimumWidth: 0
            }
        }
    }
    // Give long laptop health and time estimates the width of the whole card.
    Repeater {
        model: card.deviceCount > 1 ? card.devices.filter(item => item.internal || item.warningText) : []
        PC.Label {
            required property var modelData
            Layout.fillWidth: true
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            color: modelData.warningText ? Kirigami.Theme.negativeTextColor : card.secondaryTextColor
            text: [modelData.name, modelData.status, modelData.details, modelData.warningText].filter(Boolean).join(" · ")
        }
    }
}
