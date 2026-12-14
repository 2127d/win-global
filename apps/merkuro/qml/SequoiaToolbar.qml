// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import org.kde.kirigami as K
import org.kde.merkuro.calendar as Calendar
import org.sequoia.components as S
C.Control {
    id: bar
    required property var page
    readonly property var app: Calendar.CalendarUiUtils.appMain
    readonly property bool tasks: page.mode === Calendar.CalendarApplication.Todo
    readonly property bool hourly: page.daysToShow !== undefined
    readonly property bool todayView: page.sequoiaToday === true
    readonly property bool schedule: page.mode === Calendar.CalendarApplication.Schedule
    readonly property bool monthView: page.mode === Calendar.CalendarApplication.Month
    readonly property bool weekView: hourly && !todayView && page.daysToShow === 7
    readonly property string extendPrefix: monthView ? "sequoiaMonth" : "sequoiaSchedule"
    implicitHeight: layout.implicitHeight + topPadding + bottomPadding
    padding: 16; topPadding: 12; bottomPadding: 0
    // Override the desktop Control style’s smaller horizontal margins.
    leftPadding: page.leftPadding
    rightPadding: page.rightPadding
    background: Item {}
    contentItem: ColumnLayout {
        id: layout
        spacing: 8
        RowLayout {
            spacing: 8
            S.CircleButton {
                objectName: "sequoiaCalendarSidebarToggle"
                icon.name: bar.app?.mainDrawer.drawerOpen ? "sidebar-collapse" : "sidebar-expand"
                label: bar.app?.mainDrawer.drawerOpen ? qsTr("Hide sidebar") : qsTr("Show sidebar")
                onClicked: bar.app.mainDrawer.drawerOpen = !bar.app.mainDrawer.drawerOpen
            }
            S.CircleButton { visible: !bar.tasks; icon.name: "go-previous"; label: qsTr("Previous"); onClicked: bar.page.previousAction.trigger() }
            S.CircleButton { visible: !bar.tasks; icon.name: "go-next"; label: qsTr("Next"); onClicked: bar.page.nextAction.trigger() }
            K.Heading {
                Layout.fillWidth: true; Layout.minimumWidth: 50
                level: 2; font.pixelSize: 20; font.weight: Font.DemiBold; elide: Text.ElideRight
                text: bar.tasks ? qsTr("Tasks") : bar.monthView && bar.page.sequoiaExtended ? Qt.formatDate(bar.page.sequoiaMonthStart, "MMMM yyyy") : bar.todayView ? Qt.formatDate(Calendar.SequoiaDates.display(Calendar.DateTimeState.selectedDate), "dddd, d MMMM") : Qt.formatDate(Calendar.SequoiaDates.display(Calendar.DateTimeState.selectedDate), "MMMM yyyy")
            }
            RowLayout {
                visible: bar.schedule || bar.monthView
                spacing: 8
                S.ActionPill {
                    objectName: bar.extendPrefix + "Extend"
                    text: bar.page.sequoiaExtendedRequested ? qsTr("Single month") : qsTr("Extend view")
                    icon.name: "view-split-left-right"
                    checked: bar.page.sequoiaExtendedRequested === true
                    onClicked: bar.page.sequoiaChooseMonths(bar.page.sequoiaExtendedRequested ? 1 : bar.page.sequoiaRequestedMonths)
                }
                S.CircleButton {
                    id: extendArrow
                    objectName: bar.extendPrefix + "ExtendOptions"
                    icon.name: extendMenu.visible ? "go-up" : "go-down"
                    label: qsTr("Number of month views")
                    onClicked: extendMenu.visible ? extendMenu.close() : extendMenu.open()
                }
                S.PopupMenu {
                    id: extendMenu
                    trigger: extendArrow
                    backdropItem: bar.app ? bar.app.contentItem : bar
                    S.MenuItem {
                        objectName: bar.extendPrefix + "Months1"
                        text: qsTr("1 month"); checkable: true
                        checked: !bar.page.sequoiaExtendedRequested
                        onTriggered: bar.page.sequoiaChooseMonths(1)
                    }
                    S.MenuItem {
                        objectName: bar.extendPrefix + "Months2"
                        text: qsTr("2 months"); checkable: true
                        checked: bar.page.sequoiaExtendedRequested === true && bar.page.sequoiaRequestedMonths === 2
                        onTriggered: bar.page.sequoiaChooseMonths(2)
                    }
                    S.MenuItem {
                        objectName: bar.extendPrefix + "Months3"
                        text: qsTr("3 months"); checkable: true
                        checked: bar.page.sequoiaExtendedRequested === true && bar.page.sequoiaRequestedMonths === 3
                        onTriggered: bar.page.sequoiaChooseMonths(3)
                    }
                    S.MenuItem {
                        objectName: bar.extendPrefix + "Months4"
                        text: qsTr("4 months"); checkable: true
                        checked: bar.page.sequoiaExtendedRequested === true && bar.page.sequoiaRequestedMonths === 4
                        onTriggered: bar.page.sequoiaChooseMonths(4)
                    }
                }
            }
            S.ActionPill {
                objectName: "sequoiaWeekExtend"
                visible: bar.weekView
                text: bar.page.sequoiaExtendedRequested ? qsTr("Single week") : qsTr("Extend view")
                icon.name: "view-split-left-right"
                checked: bar.page.sequoiaExtendedRequested === true
                onClicked: bar.page.sequoiaToggleWeek()
            }
            S.ActionPill { visible: !bar.tasks && bar.width > 640; text: qsTr("Today"); onClicked: bar.page.todayAction.trigger() }
            S.ActionPill {
                objectName: "sequoiaCalendarCreate"
                text: bar.width > 650 ? (bar.tasks ? qsTr("New task") : qsTr("New event")) : ""
                icon.name: "list-add"
                Accessible.name: bar.tasks ? qsTr("New task") : qsTr("New event")
                onClicked: (bar.tasks ? bar.app.createTodoAction : bar.app.createEventAction).trigger()
            }
            S.CircleButton {
                id: more; ellipsis: true; label: qsTr("Calendar options")
                onClicked: menu.visible ? menu.close() : menu.open()
            }
            S.PopupMenu {
                id: menu; trigger: more; backdropItem: bar.app ? bar.app.contentItem : bar
                S.MenuItem { text: qsTr("Choose date…"); onTriggered: Calendar.CalendarApplication.action("open_date_changer").trigger() }
                S.MenuItem { text: qsTr("Refresh calendars"); onTriggered: bar.app.refreshAllAction.trigger() }
                S.MenuItem { text: qsTr("Import calendar…"); onTriggered: Calendar.CalendarApplication.action("import_calendar").trigger() }
                S.MenuItem { text: qsTr("New task…"); onTriggered: bar.app.createTodoAction.trigger() }
                S.MenuItem { text: qsTr("Settings…"); onTriggered: bar.app.configureAction.trigger() }
            }
        }
        RowLayout {
            visible: bar.hourly && !bar.todayView
            spacing: 8
            Repeater {
                model: [{title:qsTr("Day"),action:"open_day_view",days:1},{title:qsTr("3 days"),action:"open_threeday_view",days:3},{title:qsTr("Work week"),action:"open_workweek_view",days:5},{title:qsTr("Week"),action:"open_week_view",days:7}]
                S.ActionPill {
                    required property var modelData
                    text: modelData.title; checked: bar.page.daysToShow === modelData.days
                    onClicked: Calendar.CalendarApplication.action(modelData.action).trigger()
                }
            }
            Item { Layout.fillWidth: true }
        }
        RowLayout {
            visible: bar.tasks
            spacing: 8
            S.ActionPill {
                id: sort; text: qsTr("Sort tasks"); icon.name: "view-sort"
                onClicked: sorting.visible ? sorting.close() : sorting.open()
            }
            S.PopupMenu {
                id: sorting; trigger: sort; backdropItem: bar.app ? bar.app.contentItem : bar
                S.MenuItem { text: qsTr("Due date"); onTriggered: Calendar.CalendarApplication.action("todoview_sort_by_due_date").trigger() }
                S.MenuItem { text: qsTr("Priority"); onTriggered: Calendar.CalendarApplication.action("todoview_sort_by_priority").trigger() }
                S.MenuItem { text: qsTr("Alphabetical"); onTriggered: Calendar.CalendarApplication.action("todoview_sort_alphabetically").trigger() }
                S.MenuItem { text: qsTr("Ascending"); onTriggered: Calendar.CalendarApplication.action("todoview_order_ascending").trigger() }
                S.MenuItem { text: qsTr("Descending"); onTriggered: Calendar.CalendarApplication.action("todoview_order_descending").trigger() }
            }
            S.ActionPill { text: qsTr("Completed tasks"); onClicked: Calendar.CalendarApplication.action("todoview_show_completed").trigger() }
            S.ActionPill { text: qsTr("Reset filters"); onClicked: Calendar.Filter.reset() }
            Item { Layout.fillWidth: true }
        }
    }
    Connections {
        target: Calendar.CalendarApplication
        function onOpenDateChanger() {
            if (bar.visible) {
                Calendar.DatePopupSingleton.value = Calendar.SequoiaDates.display(Calendar.DateTimeState.selectedDate)
                Calendar.DatePopupSingleton.popupParent = bar
                Calendar.DatePopupSingleton.open()
            }
        }
    }
    Connections {
        target: Calendar.DatePopupSingleton
        function onAccepted() { if (bar.visible) Calendar.DateTimeState.selectedDate = Calendar.SequoiaDates.nativeDate(Calendar.DatePopupSingleton.value); }
    }
}
