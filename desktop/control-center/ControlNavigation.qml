// SPDX-License-Identifier: MIT
import QtQuick
import org.kde.kirigami as Kirigami

// The tray has a fixed set of pages. Keep them in place so a panel activation
// can cancel a slide without a StackView exit animation moving the new page.
FocusScope {
    id: deck
    required property list<Item> pages
    property int currentIndex: 0
    readonly property Item currentItem: pages[currentIndex] ?? null
    property bool animateChanges: false
    property bool stationary: false
    property int motionDuration: Kirigami.Units.longDuration
    readonly property bool busy: slide.running
    property int previousIndex: -1
    property int outgoingIndex: -1
    property real progress: 1
    clip: true
    implicitHeight: currentItem?.implicitHeight ?? 0

    NumberAnimation {
        id: slide
        target: deck; property: "progress"
        from: 0; to: 1
        duration: deck.motionDuration
        easing.type: Easing.OutCubic
        onFinished: deck.outgoingIndex = -1
    }
    NumberAnimation {
        id: reveal
        target: deck; property: "opacity"
        from: 0.72; to: 1
        duration: Math.min(140, deck.motionDuration)
        easing.type: Easing.OutCubic
    }

    function finish() {
        slide.stop();
        reveal.stop();
        outgoingIndex = -1;
        progress = 1;
        opacity = 1;
    }
    function offset(index) {
        if (outgoingIndex < 0) return 0;
        const distance = currentIndex > outgoingIndex ? width : -width;
        return (index === currentIndex ? 1 - progress : -progress) * distance;
    }
    onCurrentIndexChanged: {
        if (previousIndex < 0) return;
        finish();
        if (animateChanges && visible && motionDuration > 1) {
            if (stationary) {
                reveal.start();
            } else {
                outgoingIndex = previousIndex;
                slide.start();
            }
        }
        previousIndex = currentIndex;
    }
    Component.onCompleted: {
        for (let i = 0; i < pages.length; ++i) {
            const page = pages[i];
            page.parent = deck;
            page.width = Qt.binding(() => deck.width);
            page.height = Qt.binding(() => deck.height);
            page.x = Qt.binding(() => deck.offset(i));
            page.visible = Qt.binding(() => i === deck.currentIndex || i === deck.outgoingIndex);
        }
        previousIndex = currentIndex;
    }
}
