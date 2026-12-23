// SPDX-License-Identifier: MIT
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC
import org.kde.plasma.workspace.calendar as PlasmaCalendar
import org.kde.plasma.workspace.dbus as DBus
import org.kde.plasma.private.digitalclock
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as Notifications

PlasmaCore.Dialog {
    id: sidebar
    objectName: "sequoiaClockSidebar"
    // Tell the glass effect to follow the separate rounded card masks.
    title: "Sequoia Clock Sidebar"
    required property var appletInterface
    required property var configuration
    required property rect availableRect
    property bool opened: false
    property bool hadFocus: false
    // Share one asynchronous effect check across all cards on each opening.
    // Other compositors and stock blur keep the more opaque fallback.
    property bool sidebarGlass: false
    function refreshGlass() {
        DBus.SessionBus.asyncCall({
            service: "org.kde.KWin", path: "/Effects", iface: "org.kde.kwin.Effects",
            member: "isEffectLoaded", arguments: ["sequoia_liquid_glass_v6"], signature: "(s)"
        }, reply => sidebar.sidebarGlass = reply.value === true,
           () => sidebar.sidebarGlass = false);
    }
    // The Sequoia application style forwards this rounded region to KWin.
    // ListView's header lives in content coordinates, including its negative origin.
    readonly property rect sequoiaHeaderBlurRect: cards.headerItem
        ? Qt.rect(scrolling.leftPadding + cards.headerItem.x,
            scrolling.topPadding + cards.headerItem.y - cards.contentY,
            cards.headerItem.width, cards.headerItem.surface.height)
        : Qt.rect(0, 0, 0, 0)
    readonly property rect sequoiaHeaderBlurClip: Qt.rect(scrolling.leftPadding,
        scrolling.topPadding, scrolling.availableWidth, scrolling.availableHeight)
    readonly property real sequoiaHeaderBlurRadius: cards.headerItem ? cards.headerItem.surface.radius : 0
    signal settingsRequested()

    component SidebarHeaderButton: PC.ToolButton {
        id: button
        display: PC.AbstractButton.IconOnly
        implicitWidth: display === PC.AbstractButton.IconOnly ? 36 : implicitContentWidth + 24
        implicitHeight: 36
        icon.width: Kirigami.Units.iconSizes.smallMedium
        icon.height: Kirigami.Units.iconSizes.smallMedium
        background: SidebarCard {
            // The surrounding header already owns the compositor lens.
            sequoiaSidebarBlur: false
            visible: button.enabled && (button.hovered || button.down || button.visualFocus)
            focused: button.visualFocus
            pressed: button.down
            radius: Math.min(width, height) / 2
            scale: button.down ? 0.94 : 1
        }
    }

    readonly property int edgeMargin: 12
    readonly property int sidebarWidth: Math.min(400, Math.max(1, availableRect.width - edgeMargin * 2))
    readonly property int sidebarHeight: Math.max(1, availableRect.height - edgeMargin * 2)
    x: availableRect.x + availableRect.width - sidebarWidth - edgeMargin
    y: availableRect.y + edgeMargin
    location: Kirigami.Units.longDuration > 1 ? PlasmaCore.Types.RightEdge : PlasmaCore.Types.Floating
    floating: 1
    type: PlasmaCore.Dialog.PopupMenu
    backgroundHints: PlasmaCore.Dialog.NoBackground
    hideOnWindowDeactivate: false
    visible: opened
    onOpenedChanged: {
        if (opened) refreshGlass();
        if (opened) Qt.callLater(() => {
            if (!sidebar.opened) return;
            sidebar.requestActivate();
            popupHandoff.moveToSidebar();
            // Opening history acknowledges the same notifications as the tray.
            for (let row = 0; row < history.count; ++row)
                history.setData(history.index(row, 0), true, Notifications.Notifications.ReadRole);
        });
    }
    onActiveChanged: {
        if (active) hadFocus = true;
        else if (visible && hadFocus && !configuration.pin) opened = false;
    }
    onVisibleChanged: if (!visible) { opened = false; hadFocus = false; }
    readonly property Notifications.Settings settings: Notifications.Settings { id: notificationSettings }
    // Use an ungrouped view so collapsed stacks cannot hide children from the
    // handoff. DismissedRole hides Plasma popups without closing notifications
    // or removing their actions. Never touch notifications excluded from history.
    readonly property Notifications.Notifications popupHandoff: Notifications.Notifications {
        id: popupHandoff
        showExpired: false
        showDismissed: true
        showJobs: false
        groupMode: Notifications.Notifications.GroupDisabled
        ignoreBlacklistDuringInhibition: history.ignoreBlacklistDuringInhibition
        blacklistedDesktopEntries: history.blacklistedDesktopEntries
        blacklistedNotifyRcNames: history.blacklistedNotifyRcNames
        urgencies: history.urgencies
        function moveToSidebar() {
            if (!sidebar.opened || !sidebar.visible) return;
            for (let row = 0; row < count; ++row) {
                const entry = index(row, 0);
                setData(entry, true, Notifications.Notifications.ReadRole);
                setData(entry, true, Notifications.Notifications.DismissedRole);
            }
        }
        // Defer mutations until proxy models finish inserting/replacing rows.
        onCountChanged: Qt.callLater(moveToSidebar)
        onDataChanged: Qt.callLater(moveToSidebar)
        onModelReset: Qt.callLater(moveToSidebar)
    }
    readonly property Notifications.Notifications notifications: Notifications.Notifications {
        id: history
        Component.onCompleted: Qt.callLater(() => { history.window = sidebar; })
        showExpired: true
        showDismissed: true
        showJobs: false
        sortMode: Notifications.Notifications.SortByDate
        groupMode: Notifications.Notifications.GroupApplicationsFlat
        groupLimit: 1
        expandUnread: false
        ignoreBlacklistDuringInhibition: true
        blacklistedDesktopEntries: notificationSettings.historyBlacklistedApplications
        blacklistedNotifyRcNames: notificationSettings.historyBlacklistedServices
        urgencies: Notifications.Notifications.CriticalUrgency | Notifications.Notifications.NormalUrgency
            | (notificationSettings.lowPriorityHistory ? Notifications.Notifications.LowUrgency : 0)
    }
    readonly property PlasmaCalendar.EventPluginsManager eventsManager: PlasmaCalendar.EventPluginsManager {
        id: eventPlugins
        enabledPlugins: sidebar.configuration.enabledCalendarPlugins
    }
    mainItem: Item {
        id: content
        objectName: "sidebarContent"
        width: sidebar.sidebarWidth
        height: sidebar.sidebarHeight
        focus: true
        Keys.onEscapePressed: sidebar.opened = false
        // Deliberately no window-wide Rectangle: only the cards paint pixels.
        SidebarScrollView {
            id: scrolling
            anchors.fill: parent
            background: null
            contentWidth: availableWidth
            leftPadding: 6; rightPadding: 14; topPadding: 4; bottomPadding: 4
            PC.ScrollBar.vertical.background: null
            PC.ScrollBar.horizontal.policy: PC.ScrollBar.AlwaysOff
            contentItem: ListView {
                id: cards
                objectName: "sidebarScroll"
                clip: true
                spacing: 10
                boundsBehavior: Flickable.StopAtBounds
                model: history
                reuseItems: false
                remove: Transition {
                    NumberAnimation {
                        property: "x"
                        to: cards.width + scrolling.rightPadding
                        duration: Kirigami.Units.longDuration
                        easing.type: Easing.InCubic
                    }
                }
                removeDisplaced: Transition {
                    NumberAnimation {
                        property: "y"
                        duration: Kirigami.Units.longDuration
                        easing.type: Easing.OutCubic
                    }
                }
                header: Item {
                    readonly property alias surface: heading
                    width: cards.width
                    height: heading.height + 12
                    SidebarCard {
                        id: heading
                        width: parent.width
                        height: 56
                        RowLayout {
                            anchors.fill: parent; anchors.margins: 10; spacing: 2
                            PC.Label { text: qsTr("Notifications"); font.weight: Font.DemiBold; Layout.fillWidth: true; Layout.leftMargin: 6 }
                            SidebarHeaderButton {
                                objectName: "sidebarClearButton"
                                display: PC.AbstractButton.TextOnly
                                text: qsTr("Clear")
                                enabled: history.expiredNotificationsCount > 0
                                onClicked: history.clear(Notifications.Notifications.ClearExpired)
                            }
                            SidebarHeaderButton {
                                objectName: "sidebarSettingsButton"
                                icon.name: "configure"
                                text: qsTr("Configure sidebar")
                                onClicked: { sidebar.opened = false; sidebar.settingsRequested(); }
                            }
                            SidebarHeaderButton {
                                objectName: "sidebarCloseButton"
                                icon.name: "window-close"
                                text: qsTr("Close")
                                onClicked: sidebar.opened = false
                            }
                        }
                    }
                }
                delegate: Item {
                    id: notification
                    objectName: "sidebarNotificationDelegate"
                    required property int index
                    required property var model
                    readonly property bool group: model.isGroup === true
                    readonly property bool stacked: group && !model.isGroupExpanded && model.groupChildrenCount > 1
                    width: cards.width
                    height: notificationCard.height + (stacked ? 9 : 0)
                    SidebarCard { visible: notification.stacked; x: 10; y: 9; width: parent.width - 20; height: notificationCard.height; elevated: false }
                    SidebarCard { visible: notification.stacked; x: 5; y: 5; width: parent.width - 10; height: notificationCard.height; elevated: false }
                    SidebarCard {
                        id: notificationCard
                        objectName: "sidebarNotificationCard"
                        width: parent.width
                        height: notificationBody.implicitHeight + 24
                        ColumnLayout {
                            id: notificationBody
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                            spacing: 6
                            RowLayout {
                                Kirigami.Icon { source: notification.model.applicationIconName || "dialog-information"; implicitWidth: 22; implicitHeight: 22 }
                                PC.Label { text: notification.model.applicationName || qsTr("Notification"); font.weight: Font.DemiBold; Layout.fillWidth: true; elide: Text.ElideRight }
                                PC.ToolButton {
                                    visible: notification.group
                                    text: notification.model.isGroupExpanded ? qsTr("Collapse") : qsTr("Show all (%1)").arg(notification.model.groupChildrenCount)
                                    onClicked: history.setData(history.index(notification.index, 0), !notification.model.isGroupExpanded, Notifications.Notifications.IsGroupExpandedRole)
                                }
                                PC.ToolButton { visible: notification.model.closable === true; icon.name: "window-close"; text: qsTr("Dismiss"); display: PC.AbstractButton.IconOnly; onClicked: history.close(history.index(notification.index, 0)) }
                            }
                            PC.Label { visible: !notification.group; text: notification.model.summary || ""; textFormat: Text.PlainText; font.weight: Font.DemiBold; wrapMode: Text.Wrap; Layout.fillWidth: true }
                            PC.Label {
                                visible: !notification.group && text.length > 0
                                text: (notification.model.body || "").replace(/<br\s*\/?\s*>/gi, "\n").replace(/<[^>]*>/g, "").replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
                                textFormat: Text.PlainText; wrapMode: Text.Wrap; Layout.fillWidth: true
                                maximumLineCount: 6; elide: Text.ElideRight
                            }
                            Flow {
                                visible: !notification.group
                                Layout.fillWidth: true; spacing: 6
                                PC.Button { visible: notification.model.hasDefaultAction === true; text: notification.model.defaultActionLabel || qsTr("Open"); onClicked: { history.invokeDefaultAction(history.index(notification.index, 0)); sidebar.opened = false; } }
                                Repeater {
                                    model: notification.model.actionNames || []
                                    PC.Button {
                                        required property string modelData
                                        required property int index
                                        text: notification.model.actionLabels[index] || modelData
                                        onClicked: history.invokeAction(history.index(notification.index, 0), modelData)
                                    }
                                }
                            }
                        }
                    }
                }
                footer: Flow {
                    id: widgets
                    objectName: "sidebarWidgets"
                    width: cards.width
                    spacing: 18
                    topPadding: history.count > 0 ? 20 : 0
                    readonly property real tileSize: (width - spacing) / 2
                    SidebarCard {
                        objectName: "sidebarEmptyCard"
                        width: parent.width; height: 60; visible: history.count === 0
                        PC.Label { anchors.centerIn: parent; text: qsTr("You’re all caught up"); color: sidebar.sidebarGlass ? Qt.alpha(Kirigami.Theme.textColor, 0.88) : Kirigami.Theme.disabledTextColor }
                    }
                    Loader {
                        width: parent.width
                        active: sidebar.configuration.sidebarShowBatteries
                        visible: (item?.deviceCount ?? 0) > 0
                        source: "SidebarBatteries.qml"
                    }
                    Loader {
                        width: parent.width
                        active: sidebar.configuration.sidebarShowWeather
                        visible: active
                        sourceComponent: SidebarWeather { opened: sidebar.opened }
                    }
                    SidebarWidget {
                        id: calendarCard
                        objectName: "sidebarCalendarCard"
                        width: widgets.tileSize; height: width; visible: sidebar.configuration.sidebarShowCalendar
                        SidebarCalendar {
                            id: month
                            secondaryOpacity: calendarCard.secondaryOpacity
                            objectName: "sidebarMonthView"
                            anchors.fill: parent; anchors.margins: 13
                            today: sidebar.appletInterface.currentTime
                            eventPluginsManager: eventPlugins
                            firstDayOfWeek: sidebar.configuration.firstDayOfWeek === -1 ? Qt.locale().firstDayOfWeek : sidebar.configuration.firstDayOfWeek
                            onCurrentDateChanged: schedule.updateEvents()
                        }
                    }
                    SidebarClock {
                        id: clockCard
                        objectName: "sidebarClockCard"
                        width: widgets.tileSize; height: width; visible: sidebar.configuration.sidebarShowClock
                        appletInterface: sidebar.appletInterface
                        configuration: sidebar.configuration
                        animationActive: sidebar.opened && visible
                            && widgets.y + y - cards.contentY < cards.height
                            && widgets.y + y + height - cards.contentY > 0
                    }
                    SidebarWidget {
                        id: schedule
                        objectName: "sidebarScheduleCard"
                        width: widgets.tileSize; height: width; visible: sidebar.configuration.sidebarShowSchedule
                        property var entries: []
                        function updateEvents() { entries = month.daysModel.eventsForDate(month.currentDate); }
                        Component.onCompleted: Qt.callLater(updateEvents)
                        Connections { target: month.daysModel; function onAgendaUpdated(updatedDate) { schedule.updateEvents(); } }
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 16; spacing: 8
                            RowLayout {
                                PC.Label { text: qsTr("Schedule"); font.weight: Font.DemiBold; Layout.fillWidth: true }
                                PC.ToolButton { icon.name: "office-calendar"; text: qsTr("Open calendar"); display: PC.AbstractButton.IconOnly; implicitWidth: 24; implicitHeight: 24; icon.width: 16; icon.height: 16; enabled: ApplicationIntegration.calendarInstalled; onClicked: ApplicationIntegration.launchCalendar() }
                            }
                            PC.Label { text: Qt.formatDate(month.currentDate, "ddd, MMM d"); font.pixelSize: 11; opacity: schedule.islandGlass ? schedule.secondaryOpacity : 0.7; Layout.fillWidth: true }
                            PC.ScrollView {
                                Layout.fillWidth: true; Layout.fillHeight: true
                                contentWidth: availableWidth
                                background: null
                                PC.ScrollBar.horizontal.policy: PC.ScrollBar.AlwaysOff
                                Column {
                                    width: parent.width; spacing: 8
                                    Repeater {
                                        model: schedule.entries
                                        Column {
                                            required property var modelData
                                            width: parent.width; spacing: 2
                                            PC.Label { width: parent.width; text: modelData.title; textFormat: Text.PlainText; font.pixelSize: 12; font.weight: Font.DemiBold; wrapMode: Text.Wrap }
                                            PC.Label { text: modelData.isAllDay ? qsTr("All day") : Qt.formatTime(modelData.startDateTime, Qt.locale(), Locale.ShortFormat); font.pixelSize: 10; opacity: schedule.secondaryOpacity }
                                        }
                                    }
                                    PC.Label {
                                        width: parent.width; visible: schedule.entries.length === 0
                                        text: eventPlugins.enabledPlugins.length ? qsTr("No events") : qsTr("Choose calendars in Clock settings → Calendar.")
                                        font.pixelSize: 12; wrapMode: Text.Wrap; opacity: schedule.secondaryOpacity
                                    }
                                }
                            }
                        }
                    }
                    SidebarTimer {
                        objectName: "sidebarTimerCard"
                        width: widgets.tileSize; height: width; visible: sidebar.configuration.sidebarShowTimer
                        animationActive: sidebar.opened && visible
                            && widgets.y + y - cards.contentY < cards.height
                            && widgets.y + y + height - cards.contentY > 0
                    }
                    Item { width: parent.width; height: 12 }
                }
            }
        }
    }
}
