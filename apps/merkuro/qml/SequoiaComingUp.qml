// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import org.kde.kirigami as K
import org.kde.merkuro.calendar as Calendar
import org.sequoia.components as S
S.Panel {
    id: card
    objectName: "sequoiaComingUpCard"
    K.Theme.inherit: false; K.Theme.colorSet: K.Theme.View
    color: Qt.alpha(K.Theme.backgroundColor, 1); followMaterial: false; tint: 1
    Calendar.SequoiaEventFeed {
        id: feed
        date: { const d = Calendar.SequoiaDates.display(Calendar.DateTimeState.selectedDate); return new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1); }
        days: 30
    }
    ColumnLayout {
        anchors.fill: parent; anchors.margins: 16; spacing: 12
        K.Heading { text: qsTr("Coming up"); font.pixelSize: 16; font.weight: Font.DemiBold }
        ListView {
            id: list
            Layout.fillWidth: true; Layout.fillHeight: true
            clip: true; spacing: 10
            model: feed.events
            C.ScrollBar.vertical: Calendar.SequoiaGlassScrollBar {}
            delegate: S.EventCard {
                required property var modelData
                width: list.width
                title: modelData.text
                calendarColor: modelData.color
                detail: Qt.formatDate(Calendar.SequoiaDates.display(modelData.startTime), "ddd, d MMM") + " · " + (modelData.allDay ? qsTr("All day") : Qt.formatTime(Calendar.SequoiaDates.display(modelData.startTime), Qt.locale().timeFormat(Locale.ShortFormat)))
                onClicked: Calendar.CalendarUiUtils.setUpView(modelData, this)
            }
            C.Label {
                width: parent.width; wrapMode: Text.Wrap; visible: list.count === 0
                text: qsTr("No upcoming events in the next 30 days."); color: card.theme.mutedColor
            }
        }
    }
}
