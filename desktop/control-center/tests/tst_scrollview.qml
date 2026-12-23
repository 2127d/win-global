// SPDX-License-Identifier: MIT
import QtQuick
import QtTest
import "../details" as Details

Item {
    width: 320; height: 360
    Details.DetailScrollView {
        id: scroll
        width: parent.width
        height: 180
        padding: 0
        contentItem: ListView {
            id: list
            clip: true
            topMargin: 6
            bottomMargin: 8
            header: Item { height: 30 }
            delegate: Rectangle { width: list.width; height: 40 }
            boundsBehavior: Flickable.StopAtBounds
        }
    }
    TestCase {
        name: "TrayScrollFades"
        when: windowShown
        function test_history_margins_and_resize() {
            list.model = 8;
            tryCompare(list, "contentHeight", 350);
            list.positionViewAtBeginning();
            tryCompare(scroll, "scrollRange", 184);
            compare(scroll.topFade, 0);
            compare(scroll.bottomFade, 1);
            compare(scroll.fadeEnabled, GraphicsInfo.api !== GraphicsInfo.Software);
            list.contentY += scroll.fadeHeight / 2;
            fuzzyCompare(scroll.topFade, 0.5, 0.01);
            list.positionViewAtEnd();
            compare(scroll.topFade, 1);
            compare(scroll.bottomFade, 0);
            list.contentY -= scroll.fadeHeight / 2;
            fuzzyCompare(scroll.bottomFade, 0.5, 0.01);
            scroll.height = list.contentHeight + list.topMargin + list.bottomMargin;
            tryCompare(scroll, "scrollRange", 0);
            compare(scroll.topFade, 0);
            compare(scroll.bottomFade, 0);
            verify(!scroll.fadeEnabled);
            verify(!list.layer.enabled);
        }
    }
}
