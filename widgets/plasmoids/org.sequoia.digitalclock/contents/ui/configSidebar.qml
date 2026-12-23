// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils
KCMUtils.SimpleKCM {
    property alias cfg_useSidebar: sidebarToggle.checked
    property alias cfg_sidebarShowClock: clock.checked
    property alias cfg_sidebarShowBatteries: batteries.checked
    property alias cfg_sidebarShowWeather: weather.checked
    property alias cfg_sidebarShowCalendar: calendar.checked
    property alias cfg_sidebarShowTimer: timer.checked
    property alias cfg_sidebarShowSchedule: schedule.checked
    Kirigami.FormLayout {
        Controls.CheckBox { id: sidebarToggle; text: qsTr("Open the floating sidebar when clicking the clock") }
        Controls.CheckBox { id: clock; text: qsTr("Digital clock"); enabled: sidebarToggle.checked }
        Controls.CheckBox { id: batteries; text: qsTr("Batteries"); enabled: sidebarToggle.checked }
        Controls.CheckBox { id: weather; text: qsTr("Weather"); enabled: sidebarToggle.checked }
        Controls.CheckBox { id: calendar; text: qsTr("Calendar"); enabled: sidebarToggle.checked }
        Controls.CheckBox { id: schedule; text: qsTr("Schedule"); enabled: sidebarToggle.checked }
        Controls.CheckBox { id: timer; text: qsTr("Timer"); enabled: sidebarToggle.checked }
        Controls.Label {
            Kirigami.FormData.isSection: true
            text: qsTr("Weather follows the first city in KWeather, including its temperature units. Tooele, UT is used until a city is configured. Weather data: Open-Meteo.")
            wrapMode: Text.Wrap
            Layout.maximumWidth: 420
        }
    }
}
