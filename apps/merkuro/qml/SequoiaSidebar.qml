// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import org.kde.kirigami as K
import org.kde.merkuro.calendar as Calendar
import org.sequoia.components as S
K.OverlayDrawer {
    id: drawer
    objectName: "sequoiaCalendarSidebar"
    required property var mode
    property var pageStack: app?.pageStack
    property alias toolbar: heading
    property int collapsedWidth: 80
    property int expandedWidth: 250
    readonly property var app: Calendar.CalendarUiUtils.appMain
    property int prevWindowWidth: 0
    property bool refuseModal: false
    signal calendarClicked(int collectionId)
    edge: Qt.application.layoutDirection === Qt.RightToLeft ? Qt.RightEdge : Qt.LeftEdge
    modal: K.Settings.isMobile
    collapsible: !K.Settings.isMobile
    collapsedSize: collapsedWidth
    collapsed: !K.Settings.isMobile && (Calendar.Config.forceCollapsedMainDrawer || drawer.C.ApplicationWindow.window.width < 1050)
    width: collapsed ? collapsedWidth : expandedWidth
    handleVisible: modal
    // Keep the outer desktop margin; the page supplies the shared 16px gap.
    leftPadding: mirrored ? 12 : 24
    rightPadding: mirrored ? 24 : 12
    topPadding: 28; bottomPadding: 24
    background: Item {
        S.Panel { objectName: "sequoiaCalendarSidebarCard"; anchors.fill: parent; anchors.topMargin: 12; anchors.bottomMargin: 12; anchors.leftMargin: drawer.mirrored ? 0 : 12; anchors.rightMargin: drawer.mirrored ? 12 : 0; followMaterial: false; tint: 1; K.Theme.inherit: false; K.Theme.colorSet: K.Theme.View; color: Qt.alpha(K.Theme.backgroundColor, 1) }
    }
    contentItem: ColumnLayout {
        spacing: 8
        RowLayout {
            id: heading
            Layout.fillWidth: true; Layout.preferredHeight: 36
            K.Icon { source: "view-calendar"; implicitWidth: 24; implicitHeight: 24 }
            K.Heading { visible: !drawer.collapsed; Layout.fillWidth: true; text: qsTr("Calendar"); level: 2; font.pixelSize: 20; font.weight: Font.DemiBold }
        }
        S.SearchField {
            visible: !drawer.collapsed
            Layout.fillWidth: true
            placeholderText: qsTr("Filter events and tasks…")
            text: Calendar.Filter.name
            onTextEdited: Calendar.Filter.name = text
        }
        Repeater {
            model: [{title:qsTr("Today"),icon:"go-jump-today",action:"today",modes:[]},
                {title:qsTr("Month"),icon:"view-calendar-month",action:"open_month_view",modes:[Calendar.CalendarApplication.Month]},
                {title:qsTr("Week"),icon:"view-calendar-week",action:"open_week_view",modes:[Calendar.CalendarApplication.Week,Calendar.CalendarApplication.WorkWeek,Calendar.CalendarApplication.ThreeDay,Calendar.CalendarApplication.Day]},
                {title:qsTr("Schedule"),icon:"view-calendar-agenda",action:"open_schedule_view",modes:[Calendar.CalendarApplication.Schedule]},
                {title:qsTr("Tasks"),icon:"view-task",action:"open_todo_view",modes:[Calendar.CalendarApplication.Todo]}]
            S.NavigationItem {
                required property var modelData
                objectName: "sequoiaCalendarNav-" + modelData.action
                Layout.fillWidth: true
                text: drawer.collapsed ? "" : modelData.title
                description: modelData.title
                icon.name: modelData.icon
                highlighted: modelData.action === "today" ? drawer.pageStack?.currentItem?.sequoiaToday === true : drawer.pageStack?.currentItem?.sequoiaToday !== true && modelData.modes.includes(drawer.mode)
                onClicked: {
                    if (modelData.action === "today") drawer.app.showSequoiaToday()
                    else Calendar.CalendarApplication.action(modelData.action).trigger()
                    if (drawer.modal) drawer.close()
                }
            }
        }
        C.Label { visible: !drawer.collapsed; text: qsTr("My calendars"); font.weight: Font.DemiBold; Layout.topMargin: 18; Layout.bottomMargin: 4 }
        Calendar.CheckableCollectionNavigationView {
            visible: !drawer.collapsed
            Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 60
            mode: drawer.mode
            parentDrawerModal: drawer.modal
            parentDrawerCollapsed: drawer.collapsed
            onCollectionCheckChanged: Calendar.CalendarManager.save()
            onCloseParentDrawer: if (drawer.modal) drawer.close()
            clip: true
        }
        Item { visible: drawer.collapsed; Layout.fillHeight: true }
        S.ActionPill {
            Layout.alignment: Qt.AlignHCenter
            text: drawer.collapsed ? "" : qsTr("Settings")
            icon.name: "settings-configure"
            Accessible.name: qsTr("Settings")
            onClicked: drawer.app.configureAction.trigger()
        }
    }
}
