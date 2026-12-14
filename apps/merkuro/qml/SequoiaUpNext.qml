// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import org.kde.kirigami as K
import org.kde.merkuro.calendar as Calendar
import org.sequoia.components as S
S.Panel {
    id: card
    objectName: "sequoiaUpNextCard"
    required property var events
    property date now: new Date()
    readonly property var nextEvent: events.find(event => !event.allDay && Calendar.SequoiaDates.display(event.startTime).getTime() >= now.getTime()) ?? null
    property var calendarDetails: nextEvent && nextEvent.collectionId > 0
        ? Calendar.CalendarManager.getCollectionDetails(nextEvent.collectionId) : null
    readonly property string calendarName: nextEvent ? (calendarDetails?.displayName ?? "") : ""
    readonly property color eventColor: nextEvent?.color ?? theme.accentColor
    readonly property string timeUntil: {
        if (!nextEvent) return "";
        const minutes = Math.max(0, Math.ceil((Calendar.SequoiaDates.display(nextEvent.startTime).getTime() - now.getTime()) / 60000));
        if (minutes === 0) return qsTr("Starting now");
        const hours = Math.floor(minutes / 60);
        const remaining = minutes % 60;
        const hourText = hours === 1 ? qsTr("1 hour") : qsTr("%1 hours").arg(hours);
        const minuteText = remaining === 1 ? qsTr("1 minute") : qsTr("%1 minutes").arg(remaining);
        return hours ? (remaining ? qsTr("In %1 %2").arg(hourText).arg(minuteText) : qsTr("In %1").arg(hourText)) : qsTr("In %1").arg(minuteText);
    }
    implicitHeight: content.implicitHeight + 32
    K.Theme.inherit: false; K.Theme.colorSet: K.Theme.View
    color: Qt.alpha(K.Theme.backgroundColor, 1); followMaterial: false; tint: 1
    onVisibleChanged: if (visible) now = new Date()
    Timer { interval: 30000; running: card.visible; repeat: true; onTriggered: card.now = new Date() }
    ColumnLayout {
        id: content
        anchors.fill: parent; anchors.margins: 16; spacing: 12
        K.Heading { text: qsTr("Up next"); font.pixelSize: 16; font.weight: Font.DemiBold }
        C.Label {
            objectName: "sequoiaUpNextEmpty"
            visible: card.nextEvent === null
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: qsTr("No upcoming events for this day."); color: card.theme.mutedColor
        }
        Loader {
            id: eventDetails
            objectName: "sequoiaUpNextDetails"
            active: card.nextEvent !== null
            visible: active
            Layout.fillWidth: true
            sourceComponent: ColumnLayout {
                spacing: 8
                Rectangle {
                    Layout.preferredWidth: 34; Layout.preferredHeight: 34
                    radius: 10; color: Qt.alpha(card.eventColor, .14)
                    K.Icon { anchors.centerIn: parent; width: 20; height: 20; source: "view-calendar"; color: card.eventColor }
                }
                C.Label {
                    objectName: "sequoiaUpNextTitle"
                    Layout.fillWidth: true; wrapMode: Text.Wrap
                    font.pixelSize: 18; font.weight: Font.DemiBold
                    text: card.nextEvent?.text ?? ""
                }
                RowLayout {
                    spacing: 7; Layout.fillWidth: true
                    K.Icon { source: "clock-symbolic"; Layout.preferredWidth: 14; Layout.preferredHeight: 14; color: card.theme.mutedColor }
                    C.Label {
                        objectName: "sequoiaUpNextTime"
                        Layout.fillWidth: true; wrapMode: Text.Wrap
                        text: card.nextEvent ? Qt.formatTime(Calendar.SequoiaDates.display(card.nextEvent.startTime), Qt.locale().timeFormat(Locale.ShortFormat)) + " – " + Qt.formatTime(Calendar.SequoiaDates.display(card.nextEvent.endTime), Qt.locale().timeFormat(Locale.ShortFormat)) : ""
                    }
                }
                RowLayout {
                    visible: card.calendarName.length > 0
                    spacing: 7; Layout.fillWidth: true
                    Item {
                        Layout.preferredWidth: 14; Layout.preferredHeight: 14
                        Rectangle { anchors.centerIn: parent; width: 7; height: 7; radius: 3.5; color: card.eventColor }
                    }
                    C.Label { objectName: "sequoiaUpNextCalendar"; Layout.fillWidth: true; wrapMode: Text.Wrap; text: card.calendarName }
                }
                RowLayout {
                    spacing: 7; Layout.fillWidth: true
                    K.Icon { source: "chronometer"; Layout.preferredWidth: 14; Layout.preferredHeight: 14; color: card.theme.mutedColor }
                    C.Label { objectName: "sequoiaUpNextCountdown"; Layout.fillWidth: true; wrapMode: Text.Wrap; text: card.timeUntil; color: card.theme.mutedColor }
                }
                S.ActionPill {
                    objectName: "sequoiaUpNextViewEvent"
                    Layout.topMargin: 4; Layout.alignment: Qt.AlignLeft
                    text: qsTr("View event")
                    onClicked: if (card.nextEvent) Calendar.CalendarUiUtils.setUpView(card.nextEvent, this)
                }
            }
        }
        Item { Layout.fillHeight: true }
    }
}
