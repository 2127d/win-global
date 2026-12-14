// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtCore

QtObject {
    id: sync
    objectName: "sequoiaWeekScrollSync"
    property bool active: false
    property bool enabled: false
    property var firstView: null
    property var secondView: null
    readonly property var first: active ? firstView?.hourScrollView.contentItem ?? null : null
    readonly property var second: active && enabled ? secondView?.hourScrollView.contentItem ?? null : null
    readonly property real headerHeight: enabled && firstView && secondView
        ? Math.max(firstView.sequoiaHeaderHeight, secondView.sequoiaHeaderHeight) : 0
    property Settings preferences: Settings {
        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/sequoia-merkuro.ini"
        category: "Week"
        property real scrollMinute: -1
    }
    property real rememberedMinute: Number.isFinite(preferences.scrollMinute) && preferences.scrollMinute >= 0
        ? Math.min(1440, preferences.scrollMinute) : Math.max(0, new Date().getHours() - 1) * 60
    readonly property real pixelsPerMinute: firstView ? (firstView.hourScrollView.hourHeight + firstView.gridLineWidth) / 60 : 1
    property bool updating: false
    property bool ready: false

    function applyOffset(offset) {
        if (!first || first.height <= 0 || first.contentHeight <= 0) return;
        updating = true;
        let limit = Math.max(0, first.contentHeight - first.height);
        if (second) limit = Math.min(limit, Math.max(0, second.contentHeight - second.height));
        offset = Math.max(0, Math.min(limit, offset));
        for (const viewport of [first, second]) {
            if (!viewport) continue;
            const position = viewport.originY + offset;
            if (Math.abs(viewport.contentY - position) > 0.01) viewport.contentY = position;
        }
        updating = false;
    }
    function synchronize(source) {
        if (updating || !ready || !first || !source) return;
        const offset = Math.max(0, source.contentY - source.originY);
        applyOffset(offset);
        remember(offset / pixelsPerMinute);
    }
    function remember(minute) {
        rememberedMinute = Math.max(0, Math.min(1440, minute));
        // Cache the choice immediately, and flush bursts of wheel/flick changes
        // together. Destruction flushes it even when switching pages at once.
        preferences.scrollMinute = rememberedMinute;
        preferences.setValue("scrollMinute", rememberedMinute);
        saveTimer.restart();
    }
    function goToCurrentTime() {
        remember(Math.max(0, new Date().getHours() - 1) * 60);
        requestRestore();
    }
    function requestRestore() {
        ready = false;
        restoreTimer.restart();
    }
    function restore() {
        if (!active || !first || first.height <= 0 || first.contentHeight <= 0) return;
        firstView.hourScrollView.sequoiaStopScrollAnimation?.();
        if (second) secondView.hourScrollView.sequoiaStopScrollAnimation?.();
        applyOffset(rememberedMinute * pixelsPerMinute);
        ready = true;
    }
    onFirstChanged: requestRestore()
    onSecondChanged: requestRestore()
    onHeaderHeightChanged: requestRestore()
    onPixelsPerMinuteChanged: requestRestore()
    Component.onDestruction: preferences.sync()
    property Timer restoreTimer: Timer { interval: 0; onTriggered: sync.restore() }
    property Timer saveTimer: Timer { interval: 150; onTriggered: sync.preferences.sync() }

    property Connections firstChanges: Connections {
        target: sync.first
        function onContentYChanged() { sync.synchronize(sync.first); }
        function onHeightChanged() { sync.requestRestore(); }
        function onContentHeightChanged() { sync.requestRestore(); }
    }
    property Connections secondChanges: Connections {
        target: sync.second
        function onContentYChanged() { sync.synchronize(sync.second); }
        function onHeightChanged() { sync.requestRestore(); }
        function onContentHeightChanged() { sync.requestRestore(); }
    }
    property Binding firstManaged: Binding {
        target: sync.firstView; property: "sequoiaScrollManaged"
        value: true; when: sync.active && sync.firstView !== null
    }
    property Binding secondManaged: Binding {
        target: sync.secondView; property: "sequoiaScrollManaged"
        value: true; when: sync.active && sync.enabled && sync.secondView !== null
    }
    property Binding firstHeader: Binding {
        target: sync.firstView; property: "sequoiaHeaderPadding"
        value: sync.firstView ? Math.max(0, sync.headerHeight - sync.firstView.sequoiaHeaderHeight) : 0
        when: sync.enabled && sync.firstView !== null
    }
    property Binding secondHeader: Binding {
        target: sync.secondView; property: "sequoiaHeaderPadding"
        value: sync.secondView ? Math.max(0, sync.headerHeight - sync.secondView.sequoiaHeaderHeight) : 0
        when: sync.enabled && sync.secondView !== null
    }
    property Binding firstSynchronized: Binding {
        target: sync.firstView; property: "sequoiaSynchronized"
        value: true; when: sync.enabled && sync.firstView !== null
    }
    property Binding secondSynchronized: Binding {
        target: sync.secondView; property: "sequoiaSynchronized"
        value: true; when: sync.enabled && sync.secondView !== null
    }
    property Binding firstBounds: Binding {
        target: sync.first; property: "boundsBehavior"
        value: Flickable.StopAtBounds; when: sync.first !== null
    }
    property Binding secondBounds: Binding {
        target: sync.second; property: "boundsBehavior"
        value: Flickable.StopAtBounds; when: sync.second !== null
    }
}
