// SPDX-License-Identifier: MIT
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import "native" as Native

PlasmoidItem {
    id: root
    objectName: "sequoiaPanelIslands"
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool onPanel: vertical || Plasmoid.formFactor === PlasmaCore.Types.Horizontal
    readonly property bool islands: controller.active
    readonly property bool savedIslands: Plasmoid.configuration.islandsEnabled
    readonly property int extent: Math.max(24, Math.min(44, vertical ? width : height))

    Layout.minimumWidth: 24
    Layout.minimumHeight: 24
    Layout.preferredWidth: vertical ? -1 : extent
    Layout.preferredHeight: vertical ? extent : -1
    Layout.maximumWidth: vertical ? Infinity : extent
    Layout.maximumHeight: vertical ? extent : Infinity

    toolTipMainText: i18n("Panel Islands")
    toolTipSubText: !onPanel ? i18n("Add this widget to a panel.")
        : islands ? i18n("Restore the panel and Sequoia System Tray backgrounds")
                  : i18n("Clear the panel and Sequoia System Tray backgrounds")
    function toggle() {
        if (onPanel) controller.toggle()
    }
    Plasmoid.onActivated: toggle()

    Native.PanelController {
        id: controller
        anchor: root
        onSaveState: enabled => Plasmoid.configuration.islandsEnabled = enabled
    }

    fullRepresentation: PC.ToolButton {
        id: button
        objectName: "islandsButton"
        enabled: root.onPanel
        checkable: true
        checked: root.islands
        Accessible.name: root.toolTipMainText
        Accessible.description: root.toolTipSubText
        onClicked: root.toggle()
        padding: 0
        background: Rectangle {
            radius: Math.min(width, height) / 2
            color: Qt.alpha(Kirigami.Theme.textColor, button.down ? 0.19 : button.hovered ? 0.1 : 0)
            border.width: button.visualFocus ? 2 : 0
            border.color: Kirigami.Theme.highlightColor
        }
        contentItem: Item {
            // One connected bar splits into three floating marks.
            Item {
                id: glyph
                anchors.centerIn: parent
                width: Math.min(22, Math.round(Math.min(parent.width, parent.height) * 0.68))
                height: width
                readonly property color ink: Kirigami.Theme.textColor
                property real split: root.islands ? 1 : 0
                Behavior on split {
                    NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.InOutCubic }
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width
                    height: width * 0.56
                    radius: height / 2
                    color: "transparent"
                    border.color: glyph.ink
                    border.width: 1.6
                    opacity: 1 - glyph.split
                }
                Row {
                    anchors.centerIn: parent
                    spacing: glyph.width * (0.08 + glyph.split * 0.04)
                    Repeater {
                        model: 3
                        Rectangle {
                            width: glyph.width * (0.145 + glyph.split * 0.095)
                            height: width + glyph.width * glyph.split * 0.25
                            radius: width / 2
                            color: glyph.ink
                        }
                    }
                }
            }
        }
    }
}
