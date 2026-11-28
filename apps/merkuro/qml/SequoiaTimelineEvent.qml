// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as C
import org.sequoia.components as S
Rectangle {
    id: event
    objectName: "sequoiaTimelineEvent"
    property S.Theme theme: S.Theme {}
    required property string title
    required property date startTime
    required property date endTime
    required property color calendarColor
    property bool allDay: false
    property string calendarName: ""
    property bool selected: false
    readonly property bool dark: theme.dark
    radius: 8
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: Qt.tint(Qt.alpha(event.theme.windowColor, 1), Qt.alpha(event.calendarColor, event.dark ? .30 : .20)) }
        GradientStop { position: 1; color: Qt.tint(Qt.alpha(event.theme.windowColor, 1), Qt.alpha(event.calendarColor, event.dark ? .22 : .14)) }
    }
    border.width: selected ? 1 : 0
    border.color: calendarColor
    Rectangle {
        width: 4; height: parent.height; radius: 2
        color: event.calendarColor
    }
    Column {
        x: 12; y: event.height < 24 ? 0 : 4
        width: parent.width - 20; height: parent.height - y * 2
        spacing: 0; clip: true
        C.Label {
            width: parent.width; text: event.title
            font.pixelSize: 13; font.weight: Font.DemiBold
            elide: Text.ElideRight; color: event.theme.textColor
        }
        C.Label {
            visible: event.height >= 36
            width: parent.width
            text: event.allDay ? qsTr("All day") : Qt.formatTime(event.startTime, "HH:mm") + "–" + Qt.formatTime(event.endTime, "HH:mm")
            font.pixelSize: 12; color: event.theme.textColor
        }
        Row {
            visible: event.height >= 50 && event.calendarName.length > 0
            spacing: 5
            Rectangle { width: 7; height: 7; radius: 3.5; anchors.verticalCenter: parent.verticalCenter; color: event.calendarColor }
            C.Label { width: event.width - 44; text: event.calendarName; font.pixelSize: 12; elide: Text.ElideRight; color: event.theme.textColor }
        }
    }
}
