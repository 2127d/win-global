// SPDX-License-Identifier: GPL-3.0-only
// Uses Jack Faith's macOS Widgets digital readout and seconds ring.
import QtQuick
import org.kde.kirigami as Kirigami
import "MacWidgets" as MacWidgets

SidebarWidget {
    id: clock
    required property var appletInterface
    required property var configuration
    required property bool animationActive
    readonly property bool use24Hours: configuration.use24hFormat === 2
        || (configuration.use24hFormat === 1 && !/ap/i.test(Qt.locale().timeFormat(Locale.ShortFormat)))
    readonly property int displayHour: use24Hours ? appletInterface.currentTime.getHours()
        : ((appletInterface.currentTime.getHours() + 11) % 12) + 1
    readonly property real secondsAngle: ticks.secondHandAngle
    Accessible.name: appletInterface.formatTime(appletInterface.currentTime, false)
    Accessible.description: appletInterface.currentTimeZone
    function updateSeconds() { ticks.secondHandAngle = (Date.now() % 60000) / 60000 * 360; }
    onAnimationActiveChanged: if (animationActive) updateSeconds()
    Component.onCompleted: updateSeconds()
    MacWidgets.TickRing {
        id: ticks
        anchors.fill: parent
        cornerRadius: clock.radius
        roundness: 2
        outerInset: 0.055
        tickLength: 0.035
        cornerOuterExtension: 0.005
        tickWidthPx: 1.8
        baseOpacity: 0.20
        tickColor: Kirigami.Theme.textColor
    }
    Timer {
        interval: Kirigami.Units.longDuration > 1 ? 16 : 1000
        repeat: true
        running: clock.animationActive
        onTriggered: clock.updateSeconds()
    }
    MacWidgets.DigitalTime {
        anchors.centerIn: parent
        fontFamily: Kirigami.Theme.defaultFont.family
        fontPixelSize: Math.min(clock.width, clock.height) * 0.60
        availableWidth: clock.width * 0.72
        hour: clock.displayHour
        minute: clock.appletInterface.currentTime.getMinutes()
        digitOpacity: 0.88
        textColor: Kirigami.Theme.textColor
    }
}
