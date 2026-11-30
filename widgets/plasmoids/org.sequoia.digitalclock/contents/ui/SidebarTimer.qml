// SPDX-FileCopyrightText: Jack Faith
// SPDX-License-Identifier: GPL-3.0-only
// Adapted from macOS Timer 1.1. See macos-widgets-upstream.json.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC
import org.kde.kirigami as Kirigami
import org.kde.notification as Notification
import "MacWidgets" as MacWidgets

SidebarWidget {
    id: timer
    required property bool animationActive
    enum State { Idle, Running, Paused, Finished }
    property int timerState: SidebarTimer.Idle
    property alias selectedMinutes: minutes.currentIndex
    property alias selectedSeconds: seconds.currentIndex
    property real remainingMs: 0
    property real targetTime: 0
    property bool showPresets: false
    readonly property int remainingSeconds: Math.ceil(remainingMs / 1000)
    readonly property int displayMinutes: Math.floor(remainingSeconds / 60)
    readonly property int displaySeconds: remainingSeconds % 60
    signal finished()
    function updateRemaining() {
        if (timerState !== SidebarTimer.Running) return;
        remainingMs = Math.max(0, targetTime - Date.now());
        if (remainingMs === 0) {
            timerState = SidebarTimer.Finished;
            timerFinishedNotification.sendEvent();
            finished();
        }
    }
    function startTimer() {
        const duration = (selectedMinutes * 60 + selectedSeconds) * 1000;
        if (duration <= 0) return;
        remainingMs = duration;
        targetTime = Date.now() + duration;
        timerState = SidebarTimer.Running;
        showPresets = false;
    }
    function pauseTimer() {
        updateRemaining();
        if (timerState === SidebarTimer.Running) timerState = SidebarTimer.Paused;
    }
    function resumeTimer() {
        if (timerState !== SidebarTimer.Paused) return;
        targetTime = Date.now() + remainingMs;
        timerState = SidebarTimer.Running;
    }
    function cancelTimer() { timerState = SidebarTimer.Idle; remainingMs = 0; }
    function startPreset(value) { minutes.setIndex(value); seconds.setIndex(0); startTimer(); }
    Timer {
        interval: timer.animationActive ? 100 : Math.max(1, Math.min(1000, timer.remainingMs))
        repeat: true
        running: timer.timerState === SidebarTimer.Running
        onTriggered: timer.updateRemaining()
    }
    Notification.Notification {
        id: timerFinishedNotification
        componentName: "plasma_workspace"
        eventId: "notification"
        title: qsTr("Sequoia Timer")
        text: qsTr("Time’s up!")
        urgency: Notification.Notification.NormalUrgency
    }
    RowLayout {
        anchors { top: parent.top; left: parent.left; right: parent.right; margins: 13 }
        height: 20
        PC.Label { text: timer.timerState === SidebarTimer.Finished ? qsTr("Time’s up!") : qsTr("Timer"); font.pixelSize: 11; Layout.fillWidth: true }
        PC.ToolButton {
            text: timer.showPresets ? qsTr("Back") : qsTr("Presets")
            font.pixelSize: 10; implicitHeight: 22
            visible: timer.timerState === SidebarTimer.Idle
            onClicked: timer.showPresets = !timer.showPresets
        }
    }
    Item {
        id: pickerArea
        anchors { top: parent.top; left: parent.left; right: parent.right; bottom: buttons.top; topMargin: 32 }
        visible: timer.timerState === SidebarTimer.Idle && !timer.showPresets
        Row {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: -8
            spacing: timer.width * 0.16
            MacWidgets.CylinderPicker {
                id: minutes
                objectName: "sidebarTimerMinutes"
                count: 100; label: qsTr("min")
                width: timer.width * 0.22; height: pickerArea.height
                textColor: Kirigami.Theme.textColor; separatorColor: textColor
                fontFamily: Kirigami.Theme.defaultFont.family
                fontWeight: Font.Medium; fontSizeScale: 1.0
            }
            MacWidgets.CylinderPicker {
                id: seconds
                objectName: "sidebarTimerSeconds"
                count: 60; label: qsTr("sec")
                width: timer.width * 0.22; height: pickerArea.height
                textColor: Kirigami.Theme.textColor; separatorColor: textColor
                fontFamily: Kirigami.Theme.defaultFont.family
                fontWeight: Font.Medium; fontSizeScale: 1.0
            }
        }
    }
    Grid {
        anchors.centerIn: pickerArea
        columns: 3; spacing: 4
        visible: timer.timerState === SidebarTimer.Idle && timer.showPresets
        Repeater {
            model: [1, 2, 3, 5, 10, 15]
            PC.Button {
                required property int modelData
                width: (timer.width - 34) / 3; height: 28
                text: qsTr("%1m").arg(modelData); font.pixelSize: 11
                onClicked: timer.startPreset(modelData)
            }
        }
    }
    MacWidgets.CountdownDisplay {
        anchors.centerIn: pickerArea
        width: timer.width * 0.9; height: pickerArea.height * 0.90
        visible: timer.timerState !== SidebarTimer.Idle
        minutes: timer.displayMinutes; seconds: timer.displaySeconds
        fontFamily: Kirigami.Theme.defaultFont.family
        textColor: Kirigami.Theme.textColor; digitOpacity: 1
        animationsEnabled: timer.animationActive && visible && Kirigami.Units.longDuration > 1
        flashing: timer.timerState === SidebarTimer.Finished && animationsEnabled
    }
    Row {
        id: buttons
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 13 }
        height: 36; spacing: 24
        PC.ToolButton {
            objectName: "sidebarTimerCancel"
            visible: timer.timerState !== SidebarTimer.Idle
            width: 36; height: 36
            icon.width: 16; icon.height: 16
            text: qsTr("Reset"); icon.name: "window-close"; display: PC.AbstractButton.IconOnly
            background: Rectangle { radius: 18; color: Qt.alpha(Kirigami.Theme.textColor, parent.down ? 0.20 : 0.10) }
            onClicked: timer.cancelTimer()
        }
        PC.ToolButton {
            objectName: "sidebarTimerAction"
            width: 36; height: 36
            icon.width: 16; icon.height: 16
            enabled: timer.timerState !== SidebarTimer.Idle || timer.selectedMinutes > 0 || timer.selectedSeconds > 0
            text: timer.timerState === SidebarTimer.Running ? qsTr("Pause") : timer.timerState === SidebarTimer.Paused ? qsTr("Resume") : timer.timerState === SidebarTimer.Finished ? qsTr("Restart") : qsTr("Start")
            icon.name: timer.timerState === SidebarTimer.Running ? "media-playback-pause" : timer.timerState === SidebarTimer.Finished ? "view-refresh" : "media-playback-start"
            display: PC.AbstractButton.IconOnly
            opacity: enabled ? 1 : 0.35
            background: Rectangle { radius: 18; color: Qt.alpha(timer.timerState === SidebarTimer.Running ? "#ed9b36" : "#35c78a", parent.down ? 0.55 : 0.30) }
            onClicked: {
                if (timer.timerState === SidebarTimer.Running) timer.pauseTimer();
                else if (timer.timerState === SidebarTimer.Paused) timer.resumeTimer();
                else timer.startTimer();
            }
        }
    }
}
