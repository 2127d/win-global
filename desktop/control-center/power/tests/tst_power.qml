// SPDX-License-Identifier: MIT
import QtQuick
import QtTest
import ".." as Power
Item {
    id: stage; width: 442; height: 490
    Power.Preview { id: preview; anchors.fill: parent }
    TestCase {
        name: "PowerPresentation"; when: windowShown
        function find(name) { const item = findChild(preview, name); verify(!!item, name); return item; }
        function init() { stage.width=442; stage.height=490; preview.devices=[]; preview.fixture.reset(); find("powerScroll").contentItem.contentY=0; wait(40); }
        function device(name, type, percent, state = 0, present = true) {
            return { PrettyName: name, Type: type, Percent: percent, ChargeState: state,
                     Capacity: type === "Battery" ? 89 : 0, PluggedIn: present, IsPowerSupply: type === "Battery" };
        }
        function test_batteries_follow_availability() {
            const card = find("powerBatteryCard");
            verify(!card.visible);
            preview.devices = [device("Bay", "Battery", 0, 0, false), device("Phone", "Phone", 100)];
            tryCompare(card, "deviceCount", 1);
            tryCompare(card, "visible", true);
            const phone = find("batteryGauge:1");
            verify(phone.single && phone.known);
            compare(phone.percent, 100);
            compare(phone.symbol, "smartphone-symbolic");
            preview.devices = [device("Mouse", "Mouse", 0), device("Headset", "Headset", -1)];
            tryCompare(card, "deviceCount", 2);
            verify(find("batteryGauge:0").known);
            verify(!find("batteryGauge:1").known);
            preview.devices = [];
            tryCompare(card, "visible", false);
        }
        function test_battery_grid_and_status() {
            stage.width = 310;
            preview.devices = [device("Computer", "Battery", 74, 1), device("Headphones", "Headphone", 19),
                               device("Keyboard", "Keyboard", 8), device("Phone", "Phone", 93), device("Mouse", "Mouse", 40)];
            const card = find("powerBatteryCard");
            tryCompare(card, "deviceCount", 5);
            card.remainingTime = 3600000;
            card.pluggedIn = true;
            card.chargeStopThreshold = 80;
            const laptop = find("batteryGauge:0");
            verify(laptop.charging && laptop.details.includes("89%") && laptop.details.includes("80%"));
            verify(find("batteryGauge:1").chargeColor !== find("batteryGauge:2").chargeColor);
            tryVerify(() => find("batteryGauge:4").y > laptop.y);
            for (let i = 0; i < 5; ++i) {
                const gauge = find("batteryGauge:" + i);
                const point = gauge.mapToItem(card, 0, 0);
                verify(point.x >= 0 && point.x + gauge.width <= card.width);
                verify(point.y >= 0 && point.y + gauge.height <= card.height);
            }
        }
        function test_align_cards_to_view() {
            const view = find("powerView");
            const card = find("powerSleepCard");
            compare(card.mapToItem(view, 0, 0).x, 0);
            compare(card.width, view.width);
        }
        function test_profiles_and_external_changes() {
            mouseClick(find("powerProfile:power-saver")); compare(preview.fixture.activeProfile,"power-saver");
            compare(find("powerModeTitle").text,"Power Save"); verify(find("powerProfile:power-saver").checked);
            preview.fixture.activeProfile="performance"; wait(20); verify(find("powerProfile:performance").checked); verify(!find("powerProfile:power-saver").checked);
        }
        function test_unsupported_and_inhibited_profiles() {
            preview.fixture.profiles=["balanced","power-saver"]; wait(20); verify(!find("powerProfile:performance").enabled);
            preview.fixture.profiles=["balanced","power-saver","performance"]; preview.fixture.inhibitionReason="high-operating-temperature"; wait(20);
            verify(!find("powerProfile:performance").enabled); verify(find("powerConstraint").text.includes("cools down"));
            preview.fixture.profiles=[]; preview.fixture.isTlpInstalled=true; wait(20); compare(find("powerModeTitle").text,"Automatic");
        }
        function test_failed_requests_keep_backend_state() {
            preview.fixture.failChanges=true; mouseClick(find("powerProfile:performance")); wait(20);
            compare(preview.fixture.activeProfile,"balanced"); verify(find("powerProfile:balanced").checked); verify(!find("powerProfile:performance").checked); verify(find("powerError").visible);
            mouseClick(find("powerKeepAwake")); wait(20); verify(!find("powerKeepAwake").checked); verify(!preview.fixture.isManuallyInhibited);
        }
        function test_sleep_toggle_and_external_state() {
            mouseClick(find("powerKeepAwake")); verify(preview.fixture.isManuallyInhibited); verify(find("powerSleepDescription").text.includes("screen locking are blocked"));
            preview.fixture.isManuallyInhibited=false; wait(20); verify(!find("powerKeepAwake").checked);
        }
        function test_footer_and_narrow_scrolling() {
            mouseClick(find("powerSettings")); compare(preview.fixture.lastAction,"settings"); mouseClick(find("powerEnergy")); compare(preview.fixture.lastAction,"energy");
            stage.width=300; stage.height=420; wait(40);
            const footer=find("powerActionIsland"); const pos=footer.mapToItem(stage,0,0); verify(pos.x>=0); verify(pos.x+footer.width<=stage.width);
            const flick=find("powerScroll").contentItem; verify(flick.contentHeight>flick.height); flick.contentY=flick.contentHeight-flick.height; wait(20); compare(footer.mapToItem(stage,0,0).y,pos.y);
            preview.fixture.settingsAllowed=false; preview.fixture.energyAllowed=false; wait(20); verify(!footer.visible);
        }
    }
}
