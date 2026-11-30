
import QtQuick
import QtQml.Models

import org.kde.taskmanager as TaskManager

Item {
    id: plasmaTasksItem
    readonly property bool existsWindowActive: activeTaskItem !== null && activeTaskItem.isActive && !activeTaskItem.isMinimized
    property Item activeTaskItem: null
    Connections {
        target: plasmoid.configuration
        function onShowOnlyOnMaximizeChanged() { plasmaTasksItem.refreshActiveTask(); }
    }

    function refreshActiveTask() {
        let next = null;
        for (let i = 0; i < tasksRepeater.count; ++i) {
            const task = tasksRepeater.itemAt(i);
            if (task && task.isActive && !task.isMinimized
                    && (!plasmoid.configuration.showOnlyOnMaximize || task.isMaximized)) {
                next = task;
                break;
            }
        }
        activeTaskItem = next;
    }

    TaskManager.TasksModel {
        id: tasksModel
        sortMode: TaskManager.TasksModel.SortVirtualDesktop
        groupMode: TaskManager.TasksModel.GroupDisabled
        screenGeometry: root.screenGeometry
        activity: activityInfo.currentActivity
        virtualDesktop: virtualDesktopInfo.currentDesktop

        filterByScreen: plasmoid.configuration.filterByScreen
        filterByVirtualDesktop: true
        filterByActivity: true
    }
    Item{
        id: taskList
        Repeater{
            id: tasksRepeater
            model: tasksModel
            Item{
                id: task
                readonly property string appName: modelAppName !== "" ? modelAppName : discoveredAppName
                readonly property bool isMinimized: IsMinimized === true ? true : false
                readonly property bool isMaximized: IsMaximized === true ? true : false
                readonly property bool isActive: IsActive === true ? true : false
                readonly property bool isOnAllDesktops: IsOnAllVirtualDesktops === true ? true : false
                property var icon: decoration

                readonly property string modelAppName: AppName
                readonly property string modelDisplay: display

                property string title: ""
                property string discoveredAppName: ""

                readonly property var m: model

                function cleanupTitle() {
                    var text = display;
                    var t = modelDisplay;
                    var sep = t.lastIndexOf(" —– ");
                    var spacer = 4;

                    if (sep === -1) {
                        sep = t.lastIndexOf(" -- ");
                        spacer = 4;
                    }

                    if (sep === -1) {
                        sep = t.lastIndexOf(" -- ");
                        spacer = 4;
                    }

                    if (sep === -1) {
                        sep = t.lastIndexOf(" — ");
                        spacer = 3;
                    }

                    if (sep === -1) {
                        sep = t.lastIndexOf(" - ");
                        spacer = 3;
                    }

                    var dTitle = "";
                    var dAppName = "";

                    if (sep>-1) {
                        dTitle = text.substring(0, sep);
                        discoveredAppName = text.substring(sep+spacer, text.length);

                        //if title starts with application name, swap the found records
                        if (dTitle.startsWith(modelAppName)) {
                            var firstPart = dTitle;
                            dTitle = discoveredAppName;
                            discoveredAppName = firstPart;
                        }
                    }

                    if (sep>-1) {
                        title = dTitle;
                    } else {
                        title = t;
                    }
                }

                onIsActiveChanged: Qt.callLater(plasmaTasksItem.refreshActiveTask)
                onIsMinimizedChanged: Qt.callLater(plasmaTasksItem.refreshActiveTask)
                onIsMaximizedChanged: Qt.callLater(plasmaTasksItem.refreshActiveTask)

                onModelAppNameChanged: task.cleanupTitle()
                onModelDisplayChanged: task.cleanupTitle()
                Component.onCompleted: {
                    task.cleanupTitle();
                    Qt.callLater(plasmaTasksItem.refreshActiveTask);
                }

                Component.onDestruction: {
                    if (plasmaTasksItem.activeTaskItem === task) {
                        plasmaTasksItem.activeTaskItem = null;
                    }
                    Qt.callLater(plasmaTasksItem.refreshActiveTask);
                }

                function modelIndex(){
                    return tasksModel.makeModelIndex(index);
                }

                function toggleMaximized() {
                    tasksModel.requestToggleMaximized(modelIndex());
                }

                function toggleMinimized() {
                    tasksModel.requestToggleMinimized(modelIndex());
                }

                function requestClose() {
                    tasksModel.requestClose(modelIndex());
                }

                function togglePinToAllDesktops() {
                    tasksModel.requestVirtualDesktops(modelIndex(), isOnAllDesktops ? [virtualDesktopInfo.currentDesktop] : []);
                }

                function toggleKeepAbove(){
                    tasksModel.requestToggleKeepAbove(modelIndex());
                }
            }
        }
    }

    //! Functionality

    function toggleMaximized() {
        if (activeTaskItem) {
            activeTaskItem.toggleMaximized();
        }
    }

    function toggleMinimized() {
        if (activeTaskItem) {
            activeTaskItem.toggleMinimized();
        }
    }

    function requestClose() {
        if (activeTaskItem) {
            activeTaskItem.requestClose();
        }
    }

    function togglePinToAllDesktops() {
        if (activeTaskItem) {
            activeTaskItem.togglePinToAllDesktops();
        }
    }

    function toggleKeepAbove(){
        if (activeTaskItem) {
            activeTaskItem.toggleKeepAbove();
        }
    }

    //! Cycle Through Tasks
    function activateNextPrevTask(next) {
        const candidates = [];
        let active = -1;
        for (let i = 0; i < tasksRepeater.count; ++i) {
            const task = tasksRepeater.itemAt(i);
            if (!task || task.m.IsLauncher || task.m.IsStartup) continue;
            if (task.isActive) active = candidates.length;
            candidates.push(task);
        }
        if (!candidates.length) return;
        const target = active < 0 ? 0
            : (active + (next ? 1 : -1) + candidates.length) % candidates.length;
        tasksModel.requestActivate(candidates[target].modelIndex());
    }
}
