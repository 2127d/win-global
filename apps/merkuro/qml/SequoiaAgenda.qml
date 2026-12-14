// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import org.kde.kirigami as K
import org.kde.merkuro.calendar as Calendar
import org.sequoia.components as S
S.Panel {
    id: card
    objectName: "sequoiaAgendaCard"
    property date date: { const selected = Calendar.SequoiaDates.display(Calendar.DateTimeState.selectedDate); return new Date(selected.getFullYear(), selected.getMonth(), selected.getDate()); }
    property int days: 1
    property int eventCount: 0
    property string heading: days === 1 ? Qt.formatDate(date, "dddd, d MMMM") : qsTr("Coming up")
    K.Theme.inherit: false
    K.Theme.colorSet: K.Theme.View
    color: Qt.alpha(K.Theme.backgroundColor, 1)
    followMaterial: false
    tint: 1
    Connections {
        target: occurrences
        function onModelReset() { card.eventCount = occurrences.rowCount(); }
        function onRowsInserted() { card.eventCount = occurrences.rowCount(); }
        function onRowsRemoved() { card.eventCount = occurrences.rowCount(); }
    }
    ColumnLayout {
        anchors.fill: parent; anchors.margins: 16; spacing: 12
        K.Heading { Layout.fillWidth: true; level: 3; font.pixelSize: 16; font.weight: Font.DemiBold; text: card.heading; wrapMode: Text.Wrap }
        C.Label { Layout.fillWidth: true; text: card.days === 1 ? qsTr("Events and tasks for your selected day") : qsTr("The next seven days"); color: card.theme.mutedColor; wrapMode: Text.Wrap }
        ListView {
            id: list
            Layout.fillWidth: true; Layout.fillHeight: true
            clip: true; spacing: 10
            C.ScrollBar.vertical: Calendar.SequoiaGlassScrollBar {}
            C.Label {
                anchors.top: parent.top; width: parent.width
                visible: card.days > 1 && card.eventCount === 0
                text: qsTr("No upcoming events in your enabled calendars.")
                wrapMode: Text.Wrap; color: card.theme.mutedColor
            }
            model: Calendar.MultiDayIncidenceModel {
                periodLength: 1
                showTodos: true
                showSubTodos: true
                active: card.visible
                model: Calendar.IncidenceOccurrenceModel {
                    id: occurrences
                    start: Calendar.SequoiaDates.nativeDate(card.date)
                    length: card.days
                    calendar: Calendar.CalendarManager.calendar
                    filter: Calendar.Filter
                }
            }
            delegate: Column {
                id: day
                required property var incidences
                required property var periodStartDate
                width: list.width
                spacing: 8
                C.Label {
                    visible: card.days > 1 && day.incidences.length > 0
                    text: Qt.formatDate(Calendar.SequoiaDates.display(day.periodStartDate), "ddd, d MMM")
                    font.weight: Font.DemiBold
                    color: card.theme.mutedColor
                }
                C.Label {
                    visible: card.days === 1 && day.incidences.length === 0
                    width: parent.width
                    text: qsTr("Nothing planned. Enjoy the space, or add an event.")
                    wrapMode: Text.Wrap; color: card.theme.mutedColor
                }
                Repeater {
                    model: day.incidences
                    delegate: Column {
                        required property var modelData
                        width: day.width; spacing: 8
                        Repeater {
                            model: parent.modelData
                            delegate: S.EventCard {
                                objectName: isTask ? "sequoiaAgendaTask" : "sequoiaAgendaEvent"
                                required property var modelData
                                readonly property bool isTask: modelData.incidenceType === Calendar.IncidenceWrapper.TypeTodo
                                width: day.width
                                title: modelData.text
                                calendarColor: modelData.color
                                detail: isTask
                                    ? (modelData.todoCompleted ? qsTr("Completed task") : qsTr("Task"))
                                        + (modelData.allDay ? "" : " · " + qsTr("Due %1").arg(Qt.formatTime(Calendar.SequoiaDates.display(modelData.endTime), Qt.locale().timeFormat(Locale.ShortFormat))))
                                    : modelData.allDay ? qsTr("All day") : Qt.formatTime(Calendar.SequoiaDates.display(modelData.startTime), Qt.locale().timeFormat(Locale.ShortFormat)) + " – " + Qt.formatTime(Calendar.SequoiaDates.display(modelData.endTime), Qt.locale().timeFormat(Locale.ShortFormat))
                                onClicked: Calendar.CalendarUiUtils.setUpView(modelData, this)
                            }
                        }
                    }
                }
            }
        }
        S.ActionPill {
            text: qsTr("New event"); icon.name: "list-add"
            onClicked: Calendar.IncidenceEditorManager.openNewIncidenceEditorDialog(card.C.ApplicationWindow.window, Calendar.IncidenceWrapper.TypeEvent, Calendar.SequoiaDates.nativeDate(card.date))
        }
        S.ActionPill {
            text: qsTr("Add task"); icon.name: "list-add"
            onClicked: Calendar.IncidenceEditorManager.openNewIncidenceEditorDialog(card.C.ApplicationWindow.window, Calendar.IncidenceWrapper.TypeTodo, Calendar.SequoiaDates.nativeDate(card.date))
        }
    }
}
