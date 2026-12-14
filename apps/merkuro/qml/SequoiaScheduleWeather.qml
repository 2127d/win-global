// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtCore
import QtQuick.Controls as C
import QtQuick.Layouts
import QtQml.Models
import org.kde.kirigami as K
import org.kde.merkuro.calendar as Calendar
import org.sequoia.components as S
import org.sequoia.merkuro 1.0 as Native

S.Panel {
    id: panel
    objectName: "sequoiaScheduleWeather"
    radius: S.Tokens.panelRadius + 6
    K.Theme.inherit: false
    K.Theme.colorSet: K.Theme.View
    color: Qt.alpha(K.Theme.backgroundColor, 1)
    followMaterial: false
    tint: 1
    HoverHandler { id: panelHover }
    property date month: Calendar.SequoiaDates.display(Calendar.DateTimeState.currentDate)
    property int monthCount: 1
    readonly property bool splitView: monthCount > 1
    Settings {
        id: weatherPreferences
        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/sequoia-merkuro.ini"
        category: "ScheduleWeather"
        property int monthOffset: 0
    }
    readonly property int monthOffset: Math.max(0, Math.min(monthCount - 1, weatherPreferences.monthOffset))
    function chooseMonth(offset) {
        weatherPreferences.monthOffset = Math.max(0, Math.min(monthCount - 1, offset));
        weatherPreferences.setValue("monthOffset", weatherPreferences.monthOffset);
        weatherPreferences.sync();
    }
    property var eventDays: []
    property var forecasts: weather.forecasts
    readonly property date monthStart: new Date(month.getFullYear(), month.getMonth() + monthOffset, 1)
    readonly property int monthLength: new Date(monthStart.getFullYear(), monthStart.getMonth() + 1, 0).getDate()
    Native.ScheduleWeather { id: weather; objectName: "sequoiaScheduleWeatherSource" }

    Calendar.SequoiaListScrollMemory {
        id: weatherScrollMemory
        objectName: "sequoiaWeatherScrollMemory"
        view: list
        active: panel.visible
        positionKey: "weather/" + Qt.formatDate(panel.monthStart, "yyyy-MM")
        keyAt: function(index) { return panel.eventDays[index]?.key ?? ""; }
        indexForKey: function(key) {
            const index = panel.eventDays.findIndex(day => day.key >= key);
            return index >= 0 ? index : Math.max(0, panel.eventDays.length - 1);
        }
        defaultIndex: function() {
            const today = Qt.formatDate(new Date(), "yyyy-MM-dd");
            return Math.max(0, panel.eventDays.findIndex(day => day.key >= today));
        }
    }

    function rebuild() {
        const days = [];
        for (let i = 0; i < periods.count; ++i) {
            const period = periods.objectAt(i);
            if (!period) continue;
            const seen = new Set();
            const titles = [];
            for (const row of period.incidences) {
                for (const event of row) {
                    const key = String(event.incidenceId) + ":" + Calendar.SequoiaDates.display(event.startTime).getTime();
                    if (!seen.has(key)) { seen.add(key); titles.push(event.text); }
                }
            }
            if (titles.length) days.push({date: Calendar.SequoiaDates.display(period.periodStartDate),
                key: Qt.formatDate(Calendar.SequoiaDates.display(period.periodStartDate), "yyyy-MM-dd"), titles: titles});
        }
        days.sort((a, b) => a.date.getTime() - b.date.getTime());
        eventDays = days;
        weatherScrollMemory.requestRestore();
    }
    Instantiator {
        id: periods
        model: Calendar.MultiDayIncidenceModel {
            periodLength: 1; showTodos: false; showSubTodos: false
            active: panel.visible
            model: Calendar.IncidenceOccurrenceModel {
                start: Calendar.SequoiaDates.nativeDate(panel.monthStart); length: panel.monthLength
                calendar: Calendar.CalendarManager.calendar
                filter: Calendar.Filter
            }
        }
        delegate: QtObject {
            required property var incidences
            required property var periodStartDate
            onIncidencesChanged: Qt.callLater(panel.rebuild)
            onPeriodStartDateChanged: Qt.callLater(panel.rebuild)
        }
        onObjectAdded: Qt.callLater(panel.rebuild)
        onObjectRemoved: Qt.callLater(panel.rebuild)
    }
    function condition(code) {
        if (code === undefined) return qsTr("Forecast");
        if (code === 0) return qsTr("Clear skies");
        if (code <= 2) return qsTr("Partly cloudy");
        if (code === 3) return qsTr("Cloudy");
        if (code <= 48) return qsTr("Fog");
        if (code <= 57) return qsTr("Drizzle");
        if (code <= 67) return qsTr("Rain");
        if (code <= 77) return qsTr("Snow");
        if (code <= 82) return qsTr("Rain showers");
        if (code <= 86) return qsTr("Snow showers");
        return qsTr("Thunderstorms");
    }
    function icon(code) {
        if (code === undefined) return "weather-none-available";
        if (code === 0) return "weather-clear";
        if (code <= 2) return "weather-few-clouds";
        if (code === 3) return "weather-overcast";
        if (code <= 48) return "weather-fog";
        if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "weather-snow";
        if (code >= 95) return "weather-storm";
        return "weather-showers";
    }
    ColumnLayout {
        anchors.fill: parent; anchors.margins: 16; spacing: 12
        RowLayout {
            Layout.fillWidth: true
            Layout.rightMargin: 0
            K.Heading { Layout.fillWidth: true; text: qsTr("Weather for your plans"); font.pixelSize: 17; font.weight: Font.DemiBold; wrapMode: Text.Wrap }
            S.CircleButton {
                implicitWidth: 32; implicitHeight: 32
                icon.name: "view-refresh"; label: qsTr("Refresh weather")
                enabled: !weather.loading
                onClicked: weather.reloadLocations()
            }
        }
        RowLayout {
            visible: panel.splitView
            Layout.fillWidth: true
            Layout.rightMargin: 0
            C.Label {
                Layout.fillWidth: true; wrapMode: Text.Wrap
                text: Qt.formatDate(panel.monthStart, "MMMM yyyy")
                font.weight: Font.DemiBold
            }
            S.CircleButton {
                objectName: "sequoiaScheduleWeatherPrevious"
                icon.name: "go-previous"; label: qsTr("Weather for previous month")
                enabled: panel.monthOffset > 0
                onClicked: panel.chooseMonth(panel.monthOffset - 1)
            }
            S.CircleButton {
                objectName: "sequoiaScheduleWeatherNext"
                icon.name: "go-next"; label: qsTr("Weather for next month")
                enabled: panel.monthOffset < panel.monthCount - 1
                onClicked: panel.chooseMonth(panel.monthOffset + 1)
            }
        }
        S.ThemeSelector {
            objectName: "sequoiaWeatherLocationPicker"
            theme: panel.theme
            backdropItem: panel
            Layout.fillWidth: true
            Layout.rightMargin: 0
            visible: weather.locations.length > 0
            model: weather.locations; textRole: "name"
            currentIndex: weather.currentIndex
            Accessible.name: qsTr("Forecast location")
            onActivated: weather.currentIndex = currentIndex
        }
        C.Label {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: weather.status; color: panel.theme.mutedColor
            font.pixelSize: 12
        }
        ListView {
            id: list
            objectName: "sequoiaScheduleForecastDays"
            Layout.fillWidth: true; Layout.fillHeight: true
            clip: true; spacing: 12
            model: panel.eventDays
            readonly property real cardWidth: width
            C.ScrollBar.vertical: Calendar.SequoiaGlassScrollBar {
                id: forecastScrollBar
                objectName: "sequoiaWeatherScrollBar"
                hoverOnly: true; panelHovered: panelHover.hovered
                z: 20
            }
            // Fades stay below the floating scrollbar.
            Rectangle {
                parent: list
                objectName: "sequoiaWeatherTopFade"
                anchors.top: parent.top; anchors.left: parent.left
                width: list.cardWidth; height: Math.min(28, list.height / 4)
                z: 10
                opacity: list.contentHeight > list.height && !list.atYBeginning ? 1 : 0
                gradient: Gradient {
                    GradientStop { position: 0; color: panel.color }
                    GradientStop { position: 1; color: Qt.alpha(panel.color, 0) }
                }
                Behavior on opacity { NumberAnimation { duration: panel.theme.duration } }
            }
            Rectangle {
                parent: list
                objectName: "sequoiaWeatherBottomFade"
                anchors.bottom: parent.bottom; anchors.left: parent.left
                width: list.cardWidth; height: Math.min(28, list.height / 4)
                z: 10
                opacity: list.contentHeight > list.height && !list.atYEnd ? 1 : 0
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.alpha(panel.color, 0) }
                    GradientStop { position: 1; color: panel.color }
                }
                Behavior on opacity { NumberAnimation { duration: panel.theme.duration } }
            }
            delegate: S.Panel {
                id: day
                objectName: "sequoiaScheduleForecastDay"
                required property var modelData
                readonly property var forecast: modelData.key < Qt.formatDate(new Date(), "yyyy-MM-dd")
                    ? null : panel.forecasts[modelData.key] || null
                width: list.cardWidth
                implicitHeight: content.implicitHeight + 32
                radius: S.Tokens.panelRadius
                followMaterial: false; tint: 1
                color: Qt.tint(panel.color, Qt.alpha(panel.theme.accentColor, .055))
                ColumnLayout {
                    id: content
                    anchors.fill: parent; anchors.margins: 16; spacing: 8
                    C.Label { Layout.fillWidth: true; text: Qt.formatDate(day.modelData.date, "dddd, d MMM"); font.weight: Font.DemiBold; wrapMode: Text.Wrap }
                    C.Label {
                        Layout.fillWidth: true; wrapMode: Text.Wrap
                        text: day.modelData.titles.join(" · "); color: panel.theme.mutedColor
                        maximumLineCount: 3; elide: Text.ElideRight
                    }
                    RowLayout {
                        visible: day.forecast !== null
                        K.Icon { Layout.preferredWidth: 40; Layout.preferredHeight: 40; source: panel.icon(day.forecast?.weather_code) }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 3
                            C.Label {
                                Layout.fillWidth: true; wrapMode: Text.Wrap
                                font.pixelSize: 22; font.weight: Font.DemiBold
                                text: day.forecast ? Math.round(day.forecast.temperature_2m_max) + "° / " + Math.round(day.forecast.temperature_2m_min) + weather.temperatureUnit : ""
                            }
                            C.Label { Layout.fillWidth: true; wrapMode: Text.Wrap; text: panel.condition(day.forecast?.weather_code) }
                        }
                    }
                    C.Label {
                        Layout.fillWidth: true; wrapMode: Text.Wrap
                        visible: day.forecast?.precipitation_probability_max !== undefined
                        text: qsTr("Precipitation chance %1%").arg(Math.round(day.forecast?.precipitation_probability_max ?? 0))
                        color: panel.theme.mutedColor
                    }
                    C.Label {
                        Layout.fillWidth: true; wrapMode: Text.Wrap; visible: !day.forecast
                        color: panel.theme.mutedColor
                        text: day.modelData.key < Qt.formatDate(new Date(), "yyyy-MM-dd") ? qsTr("Past date · forecast unavailable")
                            : day.modelData.key > Qt.formatDate(new Date(Date.now() + 15 * 86400000), "yyyy-MM-dd") ? qsTr("Forecast available closer to the date")
                            : weather.loading ? qsTr("Loading forecast…") : qsTr("Forecast unavailable for this day")
                    }
                }
            }
            C.Label {
                visible: list.count === 0; width: list.cardWidth; wrapMode: Text.Wrap
                text: qsTr("Weather cards appear here for days with events in this month.")
                color: panel.theme.mutedColor
            }
        }
        C.Label {
            Layout.fillWidth: true; font.pixelSize: 11; color: panel.theme.mutedColor
            text: qsTr("Forecast: <a href='https://open-meteo.com/'>Open-Meteo</a>")
            onLinkActivated: link => Qt.openUrlExternally(link)
        }
    }
}
