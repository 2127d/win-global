// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtTest
import "../../widgets/plasmoids/org.kpple.kppleMenu/contents/ui" as Kpple

TestCase {
    id: test
    name: "KppleMenuDelegate"
    when: windowShown
    visible: true
    width: 320; height: 180
    Component {
        id: delegate
        Kpple.ListDelegate {
            width: 280
            text: "Lock Screen"
            shortcutText: "⌃⌘Q"
        }
    }
    SignalSpy { id: clicks; signalName: "clicked" }
    function test_hover_click_and_keyboard() {
        const button = createTemporaryObject(delegate, test);
        verify(button !== null);
        verify(button.implicitHeight >= 28);
        verify(button.contentItem.implicitWidth <= button.availableWidth);
        clicks.target = button;
        clicks.clear();
        mouseMove(button, button.width / 2, button.height / 2);
        tryCompare(button, "hovered", true);
        mouseClick(button, button.width / 2, button.height / 2);
        compare(clicks.count, 1);
        button.forceActiveFocus();
        keyClick(Qt.Key_Space);
        compare(clicks.count, 2);
    }
}
