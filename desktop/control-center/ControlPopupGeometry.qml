// SPDX-License-Identifier: MIT
import QtQuick

// Use intrinsic dimensions from the first frame of a new panel selection.
// Only resize an already open, framed page with motion.
QtObject {
    id: geometry
    property real targetWidth: 418
    property real targetHeight: 380
    property bool active: false
    property int duration: 200
    property real width: targetWidth
    property real height: targetHeight
    property bool ready: false
    readonly property bool running: widthMotion.running || heightMotion.running
    // Plasma updates the popup borders during resize. Sample the resulting
    // motion policy outside that callback to avoid a border/size binding loop.
    property bool instant: false
    readonly property int appliedWidth: Math.round(instant || !ready ? targetWidth : width)
    readonly property int appliedHeight: Math.round(instant || !ready ? targetHeight : height)
    function updateMotion() {
        if (instant === (duration <= 0)) return;
        instant = duration <= 0;
        reset();
    }
    Component.onCompleted: updateMotion()
    function schedule() { if (active && !instant) settle.restart(); }
    onTargetWidthChanged: schedule()
    onTargetHeightChanged: schedule()
    onDurationChanged: Qt.callLater(updateMotion)
    onActiveChanged: reset()
    function reset() {
        ready = false;
        widthMotion.stop(); heightMotion.stop(); settle.stop();
        schedule();
    }
    function retarget(animation, name, value) {
        if (Math.abs((animation.running ? animation.to : geometry[name]) - value) < 0.5) return;
        animation.stop();
        animation.from = geometry[name];
        animation.to = value;
        animation.start();
    }
    readonly property Timer settle: Timer {
        interval: 16
        onTriggered: {
            if (!geometry.active) return;
            if (!geometry.ready || geometry.duration <= 0) {
                widthMotion.stop(); heightMotion.stop();
                geometry.width = geometry.targetWidth;
                geometry.height = geometry.targetHeight;
                geometry.ready = true;
            } else {
                geometry.retarget(widthMotion, "width", geometry.targetWidth);
                geometry.retarget(heightMotion, "height", geometry.targetHeight);
            }
        }
    }
    readonly property NumberAnimation widthMotion: NumberAnimation {
        target: geometry; property: "width"; duration: geometry.duration; easing.type: Easing.OutCubic
    }
    readonly property NumberAnimation heightMotion: NumberAnimation {
        target: geometry; property: "height"; duration: geometry.duration; easing.type: Easing.OutCubic
    }
}
