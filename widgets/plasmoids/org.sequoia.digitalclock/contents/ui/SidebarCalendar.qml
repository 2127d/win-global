// SPDX-License-Identifier: MIT
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC
import org.kde.plasma.workspace.calendar as PlasmaCalendar
import org.kde.kirigami as Kirigami

Item {
    id: month
    required property date today
    required property real secondaryOpacity
    required property var eventPluginsManager
    property int firstDayOfWeek: Qt.locale().firstDayOfWeek
    property date currentDate: today
    readonly property alias selectedMonth: backend.month
    readonly property alias selectedYear: backend.year
    readonly property alias daysModel: backend.daysModel
    function changeMonth(offset) {
        const date = new Date(backend.year, backend.month - 1 + offset, 1);
        backend.goToYearAndMonth(date.getFullYear(), date.getMonth() + 1);
    }
    PlasmaCalendar.Calendar {
        id: backend
        days: 7
        weeks: 6
        firstDayOfWeek: month.firstDayOfWeek
        today: month.today
        Component.onCompleted: daysModel.setPluginsManager(month.eventPluginsManager)
    }
    ColumnLayout {
        anchors.fill: parent
        spacing: 3
        RowLayout {
            spacing: 0
            PC.Label {
                text: backend.monthName.toLocaleUpperCase()
                font.pixelSize: 11; font.weight: Font.DemiBold
                Layout.fillWidth: true; elide: Text.ElideRight
            }
            PC.ToolButton { text: qsTr("Previous month"); icon.name: "go-previous"; display: PC.AbstractButton.IconOnly; implicitWidth: 22; implicitHeight: 24; icon.width: 12; icon.height: 12; onClicked: month.changeMonth(-1) }
            PC.ToolButton { text: qsTr("Next month"); icon.name: "go-next"; display: PC.AbstractButton.IconOnly; implicitWidth: 22; implicitHeight: 24; icon.width: 12; icon.height: 12; onClicked: month.changeMonth(1) }
        }
        Row {
            Layout.fillWidth: true
            Repeater {
                model: 7
                PC.Label {
                    required property int index
                    width: parent.width / 7
                    text: Qt.locale().standaloneDayName(((month.firstDayOfWeek + index - 1 + 7) % 7) + 1, Locale.NarrowFormat)
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: 10; opacity: month.secondaryOpacity
                }
            }
        }
        Grid {
            id: days
            columns: 7
            Layout.fillWidth: true
            Layout.fillHeight: true
            Repeater {
                model: backend.daysModel
                PC.AbstractButton {
                    id: cell
                    required property var model
                    objectName: "sidebarDay-" + model.dayNumber
                    width: days.width / 7
                    height: days.height / 6
                    readonly property date date: new Date(model.yearNumber, model.monthNumber - 1, model.dayNumber)
                    readonly property bool selected: date.toDateString() === month.currentDate.toDateString()
                    readonly property bool isToday: date.toDateString() === month.today.toDateString()
                    Accessible.name: Qt.formatDate(date, Qt.locale(), Locale.LongFormat)
                    onClicked: {
                        month.currentDate = date;
                        if (!model.isCurrent) backend.goToYearAndMonth(model.yearNumber, model.monthNumber);
                    }
                    background: Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(parent.width, parent.height); height: width; radius: width / 2
                        color: cell.selected ? Kirigami.Theme.highlightColor : cell.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.1) : "transparent"
                        border.width: cell.visualFocus || (cell.isToday && !cell.selected) ? 1 : 0
                        border.color: Kirigami.Theme.highlightColor
                    }
                    contentItem: PC.Label {
                        text: cell.model.dayLabel || cell.model.dayNumber
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        font.pixelSize: 11
                        color: cell.selected ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                        opacity: cell.model.isCurrent ? 1 : 0.35
                    }
                }
            }
        }
    }
}
