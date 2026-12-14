// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQml.Models
import org.kde.merkuro.calendar as Calendar
// Flatten the native per-day occurrence model. Recurrence expansion, collection
// selection, and filtering remain owned by Merkuro.
Item {
    id: feed
    visible: false
    property date date: { const selected = Calendar.SequoiaDates.display(Calendar.DateTimeState.selectedDate); return new Date(selected.getFullYear(), selected.getMonth(), selected.getDate()); }
    property int days: 1
    property var events: []
    function rebuild() {
        const result = [];
        const seen = new Set();
        for (let day = 0; day < periods.count; ++day) {
            const period = periods.objectAt(day);
            if (!period) continue;
            for (const row of period.incidences) {
                for (const event of row) {
                    const key = String(event.incidenceId) + ":" + Calendar.SequoiaDates.display(event.startTime).getTime();
                    if (!seen.has(key)) { seen.add(key); result.push(event); }
                }
            }
        }
        result.sort((a, b) => Calendar.SequoiaDates.display(a.startTime).getTime() - Calendar.SequoiaDates.display(b.startTime).getTime());
        events = result;
    }
    Instantiator {
        id: periods
        model: Calendar.MultiDayIncidenceModel {
            periodLength: 1; showTodos: false; showSubTodos: false; active: true
            model: Calendar.IncidenceOccurrenceModel {
                start: Calendar.SequoiaDates.nativeDate(feed.date); length: feed.days
                calendar: Calendar.CalendarManager.calendar
                filter: Calendar.Filter
            }
        }
        delegate: QtObject {
            required property var incidences
            onIncidencesChanged: Qt.callLater(feed.rebuild)
        }
        onObjectAdded: Qt.callLater(feed.rebuild)
        onObjectRemoved: Qt.callLater(feed.rebuild)
    }
}
