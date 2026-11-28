// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import org.kde.kirigami as K
import org.kde.merkuro.calendar as Calendar
import org.sequoia.components as S
C.ScrollView {
    id: dashboard
    objectName: "sequoiaTodayDashboard"
    required property var page
    contentWidth: availableWidth
    contentHeight: grid.height
    clip: true
    C.ScrollBar.horizontal.policy: C.ScrollBar.AlwaysOff
    Calendar.SequoiaEventFeed { id: todayEvents }
    GridLayout {
        id: grid
        width: dashboard.availableWidth
        height: Math.max(dashboard.availableHeight, implicitHeight)
        columns: width >= 860 ? 3 : width >= 590 ? 2 : 1
        columnSpacing: 16; rowSpacing: 16
        S.Panel {
            id: timeline
            objectName: "sequoiaMerkuroCalendar"
            Layout.column: 0; Layout.row: 0; Layout.rowSpan: grid.columns > 1 ? 2 : 1
            Layout.fillWidth: true; Layout.fillHeight: true
            Layout.preferredWidth: grid.columns === 3 ? 460 : 360; Layout.minimumWidth: 260
            Layout.minimumHeight: 560
            K.Theme.inherit: false; K.Theme.colorSet: K.Theme.View
            color: Qt.alpha(K.Theme.backgroundColor, 1); followMaterial: false; tint: 1
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 16; spacing: 12
                RowLayout {
                    K.Heading { text: qsTr("Today"); font.pixelSize: 20; font.weight: Font.DemiBold }
                    C.Label { text: todayEvents.events.length === 1 ? qsTr("1 event") : qsTr("%1 events").arg(todayEvents.events.length); color: timeline.theme.mutedColor }
                    Item { Layout.fillWidth: true }
                }
                Calendar.BasicInternalHourlyView {
                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 0
                    startDate: { const date = Calendar.DateTimeState.selectedDate; return new Date(date.getFullYear(), date.getMonth(), date.getDate()); }
                    daysToShow: 1
                    sequoiaCompactHeader: true
                    dragDropEnabled: dashboard.page.dragDropEnabled
                    openOccurrence: dashboard.page.openOccurrence
                    clip: true
                }
            }
        }
        Calendar.SequoiaUpNext {
            Layout.column: grid.columns > 1 ? 1 : 0; Layout.row: grid.columns > 1 ? 0 : 1
            Layout.fillWidth: true; Layout.fillHeight: true
            Layout.preferredWidth: 280; Layout.minimumWidth: 240
            Layout.preferredHeight: 280; Layout.minimumHeight: Math.max(270, implicitHeight)
            events: todayEvents.events
        }
        Calendar.SequoiaTasksCard {
            Layout.column: grid.columns > 1 ? 1 : 0; Layout.row: grid.columns > 1 ? 1 : 2
            Layout.fillWidth: true; Layout.fillHeight: true
            Layout.preferredWidth: 280; Layout.minimumWidth: 240
            Layout.preferredHeight: 340; Layout.minimumHeight: 250
        }
        Calendar.SequoiaMiniCalendar {
            Layout.column: grid.columns === 3 ? 2 : 0; Layout.row: grid.columns === 3 ? 0 : grid.columns === 2 ? 2 : 3
            Layout.fillWidth: true; Layout.fillHeight: true
            Layout.preferredWidth: 280; Layout.minimumWidth: 240
            Layout.preferredHeight: 280; Layout.minimumHeight: 270
        }
        Calendar.SequoiaComingUp {
            Layout.column: grid.columns === 3 ? 2 : grid.columns === 2 ? 1 : 0
            Layout.row: grid.columns === 3 ? 1 : grid.columns === 2 ? 2 : 4
            Layout.fillWidth: true; Layout.fillHeight: true
            Layout.preferredWidth: 280; Layout.minimumWidth: 240
            Layout.preferredHeight: 340; Layout.minimumHeight: 250
        }
    }
}
