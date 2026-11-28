// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import org.kde.kirigami as K
import org.kde.kitemmodels
import org.kde.merkuro.calendar as Calendar
import org.sequoia.components as S
S.Panel {
    id: card
    objectName: "sequoiaCalendarTasksCard"
    property var retainedTask: ({})
    function openTask(task, anchor) {
        retainedTask = {incidencePtr:task.incidencePtr, incidenceId:task.incidenceId,
            text:task.text, color:task.color, startTime:task.startTime,
            endTime:task.endTime, allDay:task.allDay, durationString:task.durationString};
        Calendar.CalendarUiUtils.setUpView(retainedTask, anchor);
    }
    K.Theme.inherit: false
    K.Theme.colorSet: K.Theme.View
    color: Qt.alpha(K.Theme.backgroundColor, 1)
    followMaterial: false; tint: 1
    ColumnLayout {
        anchors.fill: parent; anchors.margins: 16; spacing: 10
        K.Heading { text: qsTr("Tasks"); font.pixelSize: 16; font.weight: Font.DemiBold }
        ListView {
            id: todos
            objectName: "sequoiaDashboardTasks"
            Layout.fillWidth: true; Layout.fillHeight: true
            clip: true; spacing: 4
            C.ScrollBar.vertical: Calendar.SequoiaGlassScrollBar {}
            model: KDescendantsProxyModel {
                model: Calendar.TodoSortFilterProxyModel {
                    calendar: Calendar.CalendarManager.calendar
                    incidenceChanger: Calendar.CalendarManager.incidenceChanger
                    filterObject: Calendar.Filter
                    showCompleted: Calendar.TodoSortFilterProxyModel.ShowIncompleteOnly
                    sortBy: Calendar.TodoSortFilterProxyModel.DueDateColumn
                    sortAscending: true
                    showCompletedSubtodosInIncomplete: false
                }
            }
            delegate: C.ItemDelegate {
                id: taskRow
                objectName: "sequoiaDashboardTaskRow"
                required property var model
                width: todos.width
                implicitHeight: Math.max(34, implicitContentHeight + 8)
                leftPadding: 0; rightPadding: 4; topPadding: 4; bottomPadding: 4
                text: model.text
                onClicked: card.openTask(model, taskRow)
                background: Rectangle { radius: 8; color: taskRow.hovered || taskRow.visualFocus ? Qt.alpha(card.theme.accentColor, .08) : "transparent" }
                contentItem: RowLayout {
                    spacing: 8
                    C.CheckBox {
                        id: completed
                        objectName: "sequoiaDashboardTaskCheck"
                        Layout.preferredWidth: 24; Layout.preferredHeight: 24
                        padding: 3
                        checked: taskRow.model.todoCompleted
                        enabled: !taskRow.model.isReadOnly
                        Accessible.name: qsTr("Complete %1").arg(taskRow.text)
                        onClicked: taskRow.model.checked = checked ? Qt.Checked : Qt.Unchecked
                        contentItem: Item {}
                        indicator: Rectangle {
                            x: 3; y: 3; width: 18; height: 18; radius: 4
                            color: completed.checked ? card.theme.accentColor : "transparent"
                            border.width: completed.visualFocus ? 2 : 1
                            border.color: completed.checked || completed.visualFocus ? card.theme.accentColor : Qt.alpha(card.theme.textColor, .5)
                            K.Icon { anchors.centerIn: parent; width: 13; height: 13; source: "checkmark"; color: "white"; visible: completed.checked }
                        }
                    }
                    C.Label {
                        Layout.fillWidth: true; wrapMode: Text.Wrap
                        text: taskRow.text; font.strikeout: completed.checked
                        color: card.theme.textColor
                    }
                }
            }
            C.Label {
                visible: todos.count === 0
                width: parent.width; wrapMode: Text.Wrap
                text: qsTr("No tasks to show."); color: card.theme.mutedColor
            }
        }
        S.ActionPill {
            objectName: "sequoiaDashboardAddTask"
            text: qsTr("Add task"); icon.name: "list-add"
            onClicked: Calendar.CalendarUiUtils.appMain.createTodoAction.trigger()
        }
    }
}
