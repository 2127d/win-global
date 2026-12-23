// SPDX-License-Identifier: MIT
import QtQuick
import "../details" as Details

Details.DetailSurface {
    id: card
    objectName: "powerBatteryCard"
    required property var batteries
    property alias pluggedIn: content.pluggedIn
    property alias remainingTime: content.remainingTime
    property alias chargeStopThreshold: content.chargeStopThreshold
    readonly property int deviceCount: content.deviceCount
    radius: 24
    implicitHeight: deviceCount ? content.implicitHeight + 32 : 0

    BatteryCardContent {
        id: content
        anchors.fill: parent
        anchors.margins: 16
        batteries: card.batteries
        secondaryTextColor: card.secondaryTextColor
    }
}
