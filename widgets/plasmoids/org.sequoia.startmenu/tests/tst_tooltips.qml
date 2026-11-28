// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls as Controls
import QtTest
import "../contents/ui" as Start

Item {
    width: 800; height: 620
    QtObject {
        id: menu
        property bool opened: true
        property bool launching: false
        property int motionDuration: 0
        property int feedbackDuration: 0
        property color accentColor: "blue"
        property color textColor: "black"
        property color secondaryColor: "gray"
        property var configuration: ({gridColumns: 6, shrinkOnLaunch: false})
        property var backend: ({isPinned: function() { return false; }})
    }
    ListModel { id: apps }
    // Offset and scroll the actual app collection: local coordinates must not
    // be mistaken for coordinates in the menu's overlay.
    Flickable {
        id: viewport
        x: 30; y: 90; width: 740; height: 480
        clip: true
        contentHeight: collection.height
        Start.AppCollection {
            id: collection
            width: viewport.width
            menu: menu
            sourceModel: apps
        }
    }
    Controls.Button {
        id: otherControl
        x: 10; y: 10; text: "Other control"
        Controls.ToolTip.text: "An unrelated shared tooltip"
        Controls.ToolTip.delay: 0
        Controls.ToolTip.visible: hovered
    }
    TestCase {
        name: "StartAppTooltips"
        when: windowShown
        function initTestCase() {
            for (let i = 0; i < 24; ++i)
                apps.append({display: "Application " + i, description: i % 2 ? "Play local music and listen to online radio" : "", favoriteId: "test" + i});
        }
        function tiles(item) {
            let result = [];
            for (let child of item.children) {
                if (child.objectName === "startAppTile") result.push(child);
                result = result.concat(tiles(child));
            }
            return result;
        }
        function init() {
            menu.opened = true;
            collection.listStyle = false;
            collection.columnCount = 6;
            viewport.contentY = 0;
            mouseMove(otherControl, 10, 10);
            wait(150);
        }
        function test_positions_data() {
            return [{tag: "grid", list: false, columns: 6},
                    {tag: "list-and-search", list: true, columns: 1},
                    {tag: "recommendations", list: true, columns: 2}];
        }
        function test_positions(data) {
            collection.listStyle = data.list;
            collection.columnCount = data.columns;
            wait(100);
            const all = tiles(collection);
            compare(all.length, 24);
            for (let tile of all) {
                const icon = findChild(tile, "startAppIcon");
                const tip = findChild(tile, "startAppToolTip");
                verify(icon !== null && tip !== null);
                compare(tip.parent, icon);
                compare(tip.popupType, Controls.Popup.Item);
                compare(tip.delay, 800);
                // Keep the hover lifecycle, with a shorter delay for this test.
                tip.delay = 10;
                mouseMove(otherControl, 10, 10);
                wait(50);
                const position = tile.mapToItem(collection, 0, 0);
                viewport.contentY = Math.max(0, Math.min(viewport.contentHeight - viewport.height, position.y - 80));
                wait(30);
                mouseMove(tile, tile.width / 2, tile.height / 2);
                tryCompare(tile, "hovered", true);
                tryCompare(tip, "opened", true);
                compare(tip.text, tile.description ? tile.text + "\n" + tile.description : tile.text);
                const iconPos = icon.mapToItem(null, 0, 0);
                const background = tip.background;
                const tipPos = background.mapToItem(null, 0, 0);
                // Both rectangles are in the same window coordinate space.
                verify(tipPos.x <= iconPos.x + icon.width && tipPos.x + background.width >= iconPos.x,
                       "Tooltip must align horizontally with its hovered icon");
                const gap = iconPos.y - (tipPos.y + background.height);
                verify(gap >= -1 && gap <= 16, "Tooltip must sit directly above its hovered icon; gap=" + gap);
                verify(tipPos.x >= -1 && tipPos.x + background.width <= 801, "Tooltip must fit the menu window");
                mouseMove(otherControl, 10, 10);
                tryCompare(tip, "visible", false);
                tip.delay = 800;
            }
        }
        function test_dismissal() {
            const tile = tiles(collection)[0];
            const tip = findChild(tile, "startAppToolTip");
            tip.delay = 10;
            mouseMove(tile, tile.width / 2, tile.height / 2);
            tryCompare(tip, "opened", true);
            mouseClick(tile, tile.width / 2, tile.height / 2, Qt.RightButton);
            tryCompare(tip, "visible", false);
            keyClick(Qt.Key_Escape);
            mouseMove(otherControl, 10, 10);
            mouseMove(tile, tile.width / 2, tile.height / 2);
            tryCompare(tip, "opened", true);
            menu.opened = false;
            tryCompare(tip, "visible", false);
            tip.delay = 800;
        }
    }
}
