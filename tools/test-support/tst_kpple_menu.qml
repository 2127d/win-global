// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtTest
import org.kde.kirigami as Kirigami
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
    function test_clear_pill() {
        const button = createTemporaryObject(delegate, test);
        button.Kirigami.Theme.inherit = false;
        button.Kirigami.Theme.highlightColor = "#ff0000";
        const pill = button.background.children[0];
        for (const dark of [false, true]) {
            button.Kirigami.Theme.backgroundColor = dark ? "#202124" : "#fafafa";
            mouseMove(button, 30, 12);
            tryCompare(pill, "visible", true);
            compare(pill.radius, pill.height / 2);
            compare(pill.color.r, pill.color.g);
            compare(pill.color.g, pill.color.b);
            verify(pill.color.a > 0 && pill.color.a < 0.25);
            verify(dark ? pill.color.r > 0.5 : pill.color.r < 0.5);
            mouseMove(test, 300, 100);
            tryCompare(pill, "visible", false);
        }
    }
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
