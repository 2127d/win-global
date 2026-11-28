// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtCore

QtObject {
    id: memory
    required property ListView view
    required property string positionKey
    property bool active: true
    property var defaultIndex: function() { return 0; }
    property var keyAt: function(index) { return String(index); }
    property var indexForKey: function(key) { return Number(key); }
    property bool ready: false
    property bool updating: false
    property Settings preferences: Settings {
        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/sequoia-merkuro.ini"
        category: "ScheduleScroll"
    }

    function requestRestore() {
        if (updating) return;
        ready = false;
        restoreTimer.restart();
    }
    function restore() {
        if (!active || !view || view.count === 0 || view.height <= 0 || !positionKey) return;
        let saved = null;
        try { saved = JSON.parse(preferences.value(positionKey, "null")); } catch (_) {}
        let index = saved ? indexForKey(saved.key) : defaultIndex();
        if (!Number.isFinite(index)) index = 0;
        index = Math.max(0, Math.min(view.count - 1, index));
        updating = true;
        view.positionViewAtIndex(index, ListView.Beginning);
        view.forceLayout();
        const item = view.itemAtIndex(index);
        if (item && saved && Number.isFinite(saved.offset)) {
            const offset = Math.max(0, Math.min(saved.offset, Math.max(0, item.height - 1)));
            view.contentY = Math.max(view.originY, Math.min(view.originY + Math.max(0, view.contentHeight - view.height), item.y + offset));
        }
        updating = false;
        ready = true;
    }
    function remember() {
        if (!active || !ready || updating || !view || view.count === 0 || !positionKey) return;
        // Anchor to the visible day/card, so rows above it can change height
        // without turning the saved position into a different date.
        let index = -1;
        for (const probe of [1, view.spacing + 1, 32]) {
            index = view.indexAt(view.width / 2, view.contentY + probe);
            if (index >= 0) break;
        }
        const item = index >= 0 ? view.itemAtIndex(index) : null;
        if (!item) return;
        preferences.setValue(positionKey, JSON.stringify({key: keyAt(index), offset: Math.max(0, view.contentY - item.y)}));
        saveTimer.restart();
    }
    onPositionKeyChanged: requestRestore()
    onActiveChanged: requestRestore()
    Component.onCompleted: requestRestore()
    Component.onDestruction: preferences.sync()
    property Timer restoreTimer: Timer { interval: 80; onTriggered: memory.restore() }
    property Timer saveTimer: Timer { interval: 150; onTriggered: memory.preferences.sync() }
    property Connections viewportChanges: Connections {
        target: memory.view
        function onContentYChanged() { memory.remember(); }
        function onModelChanged() { memory.requestRestore(); }
        function onCountChanged() { memory.requestRestore(); }
        function onWidthChanged() { memory.requestRestore(); }
        function onHeightChanged() { memory.requestRestore(); }
        function onContentHeightChanged() { if (!memory.ready) memory.requestRestore(); }
    }
}
