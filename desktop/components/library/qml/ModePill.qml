// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import org.kde.kirigami as K
Panel {
    id: pill
    property string mode: "light"
    property string automaticToolTip: qsTr("Configure automatic light/dark themes in Global Theme")
    signal modeSelected(string mode)
    implicitWidth: 210
    implicitHeight: Tokens.controlHeight
    radius: height / 2
    tint: .35
    readonly property int activeIndex: mode === "auto" ? 2 : mode === "dark" ? 1 : 0
    readonly property real segmentWidth: (width - 8) / 3
    Panel {
        theme:pill.theme
        objectName: "appearanceModeSelection"
        x: 4 + (pill.LayoutMirroring.enabled ? 2-pill.activeIndex : pill.activeIndex) * pill.segmentWidth
        y: 4; width: pill.segmentWidth; height: pill.height - 8
        radius: height / 2
        color: Qt.alpha(pill.theme.accentColor, .22)
        border.color: Qt.alpha(pill.theme.accentColor, .32)
        Behavior on x { NumberAnimation { duration: pill.theme.selectionDuration; easing.type: Easing.OutCubic } }
    }
    RowLayout {
        anchors.fill: parent; anchors.margins: 4; spacing: 0
        Repeater {
            model: [{mode:"light",text:qsTr("Light")},{mode:"dark",text:qsTr("Dark")},{mode:"auto",text:qsTr("Auto")}]
            C.AbstractButton {
                id: segment
                required property var modelData
                objectName: "appearanceMode-" + modelData.mode
                Layout.fillWidth:true; Layout.fillHeight:true; Layout.preferredWidth:1; Layout.minimumWidth:0
                text:modelData.text; hoverEnabled:true
                Accessible.role:Accessible.RadioButton
                Accessible.checked:pill.mode===modelData.mode
                background:Panel {
                    theme:pill.theme
                    radius:height/2
                    color:Qt.alpha(pill.theme.accentColor,segment.down ? .18 : .09)
                    opacity:segment.hovered || segment.activeFocus ? 1 : 0
                    emphasized:segment.activeFocus
                    Behavior on opacity { NumberAnimation { duration:pill.theme.duration } }
                }
                contentItem:C.Label { text:segment.text; color:pill.theme.textColor; horizontalAlignment:Text.AlignHCenter; verticalAlignment:Text.AlignVCenter; font.weight:pill.mode===segment.modelData.mode ? Font.DemiBold : Font.Normal }
                onClicked:pill.modeSelected(modelData.mode)
                C.ToolTip.visible:hovered && modelData.mode==="auto"
                C.ToolTip.text:pill.automaticToolTip
            }
        }
    }
}
