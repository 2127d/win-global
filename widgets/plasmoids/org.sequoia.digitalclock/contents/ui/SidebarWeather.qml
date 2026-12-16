// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC
import org.kde.plasma.plasma5support as Support
import org.kde.kirigami as Kirigami
SidebarWidget {
    id: card
    required property bool opened
    property var weather: ({})
    property bool busy: false
    implicitHeight: Math.max(190, width / 2)
    readonly property string helper: decodeURIComponent(Qt.resolvedUrl("../tools/sidebar-weather.py").toString().replace(/^file:\/\//, ""))
    readonly property string command: "/usr/bin/python3 '" + helper.replace(/'/g, "'\\''") + "'"
    function refresh() {
        if (!opened || busy) return;
        busy = true;
        weatherSource.connectSource(command);
    }
    onOpenedChanged: if (opened) refresh()
    Component.onCompleted: if (opened) refresh()
    Support.DataSource {
        id: weatherSource
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            card.busy = false;
            try { card.weather = JSON.parse(data.stdout); }
            catch (error) { card.weather = {error: qsTr("Weather is temporarily unavailable")}; }
        }
    }
    Timer { interval: 60000; running: card.opened; repeat: true; onTriggered: card.refresh() }
    ColumnLayout {
        anchors.fill: parent; anchors.margins: 18
        spacing: 5
        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                Layout.fillWidth: true; spacing: 1
                PC.Label { text: card.weather.city || qsTr("Weather"); font.pixelSize: 12; Layout.fillWidth: true; elide: Text.ElideRight }
                PC.Label { text: card.weather.temperature !== undefined ? card.weather.temperature + "°" : "—"; font.pixelSize: 36; font.weight: Font.Light }
            }
            ColumnLayout {
                spacing: 1
                Kirigami.Icon { source: card.weather.icon || "weather-few-clouds"; implicitWidth: 30; implicitHeight: 30; Layout.alignment: Qt.AlignRight }
                PC.Label { text: card.weather.error || card.weather.description || qsTr("Updating…"); font.pixelSize: 10; Layout.maximumWidth: 170; wrapMode: Text.Wrap; Layout.alignment: Qt.AlignRight }
                PC.Label { visible: card.weather.high !== undefined; text: qsTr("H: %1°  L: %2°").arg(card.weather.high ?? "—").arg(card.weather.low ?? "—"); font.pixelSize: 10; opacity: card.secondaryOpacity; Layout.alignment: Qt.AlignRight }
            }
        }
        Row {
            Layout.fillWidth: true; Layout.fillHeight: true
            Repeater {
                model: card.weather.hourly || []
                Column {
                    required property var modelData
                    width: parent.width / 6; spacing: 4
                    PC.Label { width: parent.width; text: Qt.formatTime(new Date(2000, 0, 1, modelData.hour), Qt.locale().timeFormat(Locale.ShortFormat).replace(/[:.]?m+/g, "")); horizontalAlignment: Text.AlignHCenter; font.pixelSize: 10; opacity: card.secondaryOpacity }
                    Kirigami.Icon { anchors.horizontalCenter: parent.horizontalCenter; source: modelData.icon; width: 23; height: 23 }
                    PC.Label { width: parent.width; text: modelData.temperature + "°"; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 11 }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            PC.Label { text: card.weather.stale ? qsTr("Last available forecast") : (card.weather.unit || ""); font.pixelSize: 9; opacity: card.secondaryOpacity - 0.05; Layout.fillWidth: true }
            PC.Label {
                text: "<a href='https://open-meteo.com/'>Open-Meteo</a>"; font.pixelSize: 9
                linkColor: Qt.alpha(Kirigami.Theme.textColor, card.secondaryOpacity)
                onLinkActivated: link => Qt.openUrlExternally(link)
            }
        }
    }
}
