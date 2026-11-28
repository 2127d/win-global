// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtCore

QtObject {
    id: memory
    required property var page
    required property string positionKey
    readonly property Flickable view: page?.flickable ?? null
    property bool ready: false
    property bool restoring: false
    property Settings preferences: Settings {
        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/sequoia-merkuro.ini"
        category: "SettingsScroll"
    }
    function requestRestore() {
        ready = false;
        restoreTimer.restart();
    }
    function restore() {
        if (!page?.visible || !view || view.height <= 0 || view.contentHeight <= 0) return;
        const low = view.originY - view.topMargin;
        const high = Math.max(low, view.originY + view.contentHeight - view.height + view.bottomMargin);
        const saved = Number(preferences.value(positionKey, 0));
        restoring = true;
        view.contentY = Math.max(low, Math.min(high, low + (Number.isFinite(saved) ? saved : 0)));
        restoring = false;
        ready = true;
    }
    function remember() {
        if (!ready || restoring || !page?.visible || !view) return;
        const range = Math.max(0, view.contentHeight - view.height + view.topMargin + view.bottomMargin);
        preferences.setValue(positionKey, Math.max(0, Math.min(range, view.contentY - view.originY + view.topMargin)));
        saveTimer.restart();
    }
    Component.onCompleted: requestRestore()
    Component.onDestruction: preferences.sync()
    property Timer restoreTimer: Timer { interval: 100; onTriggered: memory.restore() }
    property Timer saveTimer: Timer { interval: 150; onTriggered: memory.preferences.sync() }
    property Connections pageChanges: Connections {
        target: memory.page
        function onVisibleChanged() { memory.requestRestore(); }
    }
    property Connections viewChanges: Connections {
        target: memory.view
        function onContentYChanged() { memory.remember(); }
        function onWidthChanged() { memory.requestRestore(); }
        function onHeightChanged() { memory.requestRestore(); }
        function onContentHeightChanged() { memory.requestRestore(); }
    }
}
