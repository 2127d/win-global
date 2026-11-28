// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.sequoia.components as S
S.CircleButton {
    id: control
    objectName: "sequoiaCalendarChevron"
    property bool expanded: false
    implicitWidth: 26; implicitHeight: 26
    leftPadding: 0; rightPadding: 0; topPadding: 0; bottomPadding: 0
    theme.material: "glass"
    label: expanded ? qsTr("Collapse") : qsTr("Expand")
    contentItem: Item {
        Canvas {
            anchors.centerIn: parent
            width: 12; height: 8
            rotation: control.expanded ? 180 : 0
            Behavior on rotation {
                NumberAnimation { duration: control.theme.duration * 2; easing.type: Easing.InOutCubic }
            }
            property color strokeColor: control.theme.textColor
            onStrokeColorChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.strokeStyle = strokeColor;
                ctx.lineWidth = 1.5; ctx.lineCap = "round"; ctx.lineJoin = "round";
                ctx.beginPath(); ctx.moveTo(2, 2); ctx.lineTo(6, 6); ctx.lineTo(10, 2); ctx.stroke();
            }
        }
    }
}
