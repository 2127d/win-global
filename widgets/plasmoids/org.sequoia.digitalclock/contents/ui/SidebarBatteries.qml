// SPDX-License-Identifier: MIT
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.battery
import "SequoiaControls" as Controls

SidebarCard {
    id: card
    objectName: "sidebarBatteryCard"
    readonly property int deviceCount: content.deviceCount
    implicitHeight: deviceCount ? content.implicitHeight + 32 : 0

    BatteryControlModel { id: power }
    Controls.BatteryCardContent {
        id: content
        anchors.fill: parent
        anchors.margins: 16
        batteries: power
        pluggedIn: power.pluggedIn
        remainingTime: power.smoothedRemainingMsec
        chargeStopThreshold: power.chargeStopThreshold
        secondaryTextColor: Qt.alpha(Kirigami.Theme.textColor, card.secondaryOpacity)
    }
}
