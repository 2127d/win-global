// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import org.kde.kirigami as K
import org.kde.merkuro.calendar as Calendar
import org.sequoia.components as S
S.Panel {
    id: card
    objectName: "sequoiaMiniCalendar"
    K.Theme.inherit: false
    K.Theme.colorSet: K.Theme.View
    color: Qt.alpha(K.Theme.backgroundColor, 1)
    followMaterial: false; tint: 1
    implicitHeight: 280
    property date displayedMonth: Calendar.SequoiaDates.display(Calendar.DateTimeState.selectedDate)
    function moveMonth(offset) { displayedMonth = new Date(displayedMonth.getFullYear(), displayedMonth.getMonth() + offset, 1); }
    Connections { target: Calendar.DateTimeState; function onSelectedDateChanged() { card.displayedMonth = Calendar.SequoiaDates.display(Calendar.DateTimeState.selectedDate); } }
    ColumnLayout {
        anchors.fill: parent; anchors.margins: 16; spacing: 8
        RowLayout {
            Layout.fillWidth: true; spacing: 4
            K.Heading { Layout.fillWidth: true; level: 3; font.pixelSize: 16; font.weight: Font.DemiBold; text: Qt.formatDate(card.displayedMonth, "MMMM yyyy"); elide: Text.ElideRight }
            S.CircleButton { implicitWidth: 28; implicitHeight: 28; icon.name: "go-previous"; label: qsTr("Previous month"); onClicked: card.moveMonth(-1) }
            S.CircleButton { implicitWidth: 28; implicitHeight: 28; icon.name: "go-next"; label: qsTr("Next month"); onClicked: card.moveMonth(1) }
        }
        C.DayOfWeekRow { Layout.fillWidth: true; locale: Qt.locale() }
        C.MonthGrid {
            id: grid
            Layout.fillWidth: true; Layout.fillHeight: true
            month: card.displayedMonth.getMonth()
            year: card.displayedMonth.getFullYear()
            locale: Qt.locale()
            delegate: C.Label {
                required property var model
                readonly property bool selected: Qt.formatDate(model.date, "yyyy-MM-dd") === Qt.formatDate(Calendar.SequoiaDates.display(Calendar.DateTimeState.selectedDate), "yyyy-MM-dd")
                text: model.day
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                color: selected ? "white" : card.theme.textColor
                opacity: model.month === grid.month ? 1 : .35
                background: Rectangle { anchors.centerIn: parent; width: Math.min(parent.width, parent.height); height: width; radius: width/2; color: parent.selected ? card.theme.accentColor : "transparent" }
            }
            onClicked: function(date) { Calendar.DateTimeState.selectedDate = Calendar.SequoiaDates.nativeDate(date); }
        }
    }
}
