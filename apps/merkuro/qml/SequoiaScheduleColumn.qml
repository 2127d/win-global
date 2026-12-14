// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.merkuro.calendar as Calendar

QQC2.ScrollView {
    id: scrollView
    required property Calendar.SchedulePage schedulePage
    required property date startDate
    readonly property bool isCurrentItem: visible
    contentWidth: availableWidth
    QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

    ListView {
        id: scheduleListView
        clip: true
        spacing: 8
        model: Calendar.MultiDayIncidenceModel {
            periodLength: 1
            active: scrollView.isCurrentItem
            showTodos: Calendar.Config.showTodosInCalendarViews
            showSubTodos: Calendar.Config.showSubtodosInCalendarViews
            model: Calendar.IncidenceOccurrenceModel {
                start: Calendar.SequoiaDates.nativeDate(scrollView.startDate)
                length: new Date(scrollView.startDate.getFullYear(), scrollView.startDate.getMonth() + 1, 0).getDate()
                calendar: Calendar.CalendarManager.calendar
                filter: Calendar.Filter
            }
        }

        delegate: Item {
            id: day
            required property var periodStartDate
            required property var incidences
            readonly property bool today: periodStartDate.sameDay(Calendar.DateTimeState.currentDate)
            width: scheduleListView.width
            height: Calendar.Config.hideEmptyDays && !incidences.length ? 0 : Math.max(56, cards.implicitHeight + 8)
            visible: height > 0

            QQC2.ToolButton {
                id: dateButton
                width: 56
                height: 50
                text: day.periodStartDate.toLocaleDateString("ddd\nd")
                Accessible.name: day.periodStartDate.toLocaleDateString(Locale.LongFormat)
                highlighted: day.today
                onClicked: Calendar.CalendarUiUtils.openDayLayer(day.periodStartDate)
            }
            Column {
                id: cards
                anchors.left: dateButton.right
                anchors.leftMargin: 8
                anchors.right: parent.right
                anchors.rightMargin: 6
                spacing: 6
                QQC2.Button {
                    width: parent.width
                    height: 50
                    visible: !day.incidences.length
                    flat: true
                    text: i18n("Clear day.")
                    onClicked: scrollView.schedulePage.addIncidence(Calendar.IncidenceWrapper.TypeEvent, day.periodStartDate)
                }
                Repeater {
                    model: day.incidences
                    delegate: Repeater {
                        required property var modelData
                        model: modelData
                        delegate: Calendar.MonthListViewIncidenceDelegate {
                            width: Math.min(cards.width, Math.max(180, implicitWidth))
                            schedulePage: scrollView.schedulePage
                            periodStartDate: day.periodStartDate
                        }
                    }
                }
            }
            DropArea {
                anchors.fill: parent
                enabled: scrollView.schedulePage.dragDropEnabled
                onDropped: function(drop) {
                    const source = drop.source;
                    if (!source?.occurrenceDate || day.periodStartDate.sameDay(source.periodStartDate)) return;
                    const wrapper = Calendar.CalendarManager.createIncidenceWrapper();
                    wrapper.incidenceItem = Calendar.CalendarManager.incidenceItem(source.incidencePtr);
                    const offset = source.periodStartDate.msecsTo(day.periodStartDate);
                    Calendar.CalendarUiUtils.setUpIncidenceDateChange(wrapper, offset, offset, source.occurrenceDate, source);
                }
            }
        }
    }
}
