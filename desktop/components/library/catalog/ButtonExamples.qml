// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import org.sequoia.components 1.0 as S
ColumnLayout {
    id: buttons
    required property S.Theme theme
    signal acted(string message)
    property string currentPage: "appearance"
    readonly property var directions: [
        {key:"back", label:qsTr("Back"), icon:S.Icons.back},
        {key:"forward", label:qsTr("Forward"), icon:S.Icons.forward},
        {key:"up", label:qsTr("Up"), icon:"go-up"},
        {key:"down", label:qsTr("Down"), icon:"go-down"},
        {key:"first", label:qsTr("First page"), icon:"go-first"},
        {key:"last", label:qsTr("Last page"), icon:"go-last"},
        {key:"home", label:qsTr("Home"), icon:S.Icons.home}
    ]
    spacing: 16
    C.Label { text: "ActionPill"; color: buttons.theme.textColor; font.pixelSize: 16; font.weight: Font.DemiBold }
    Flow {
        Layout.fillWidth: true; spacing: 24
        ColumnLayout {
            spacing: 10
            C.Label { text: qsTr("Icon + text · Standard (42 px)"); color: buttons.theme.mutedColor; font.pixelSize: 11 }
            Item {
                implicitWidth: standard.implicitWidth; implicitHeight: 56
                S.ActionPill {
                    id: standard; objectName: "catalog-pill-standard"
                    anchors.verticalCenter: parent.verticalCenter
                    theme: buttons.theme; text: qsTr("Save look"); icon.name: S.Icons.save
                    onClicked: buttons.acted("Standard pill clicked · preview only")
                }
            }
        }
        ColumnLayout {
            spacing: 10
            C.Label { text: qsTr("Icon + text · Large (56 px)"); color: buttons.theme.mutedColor; font.pixelSize: 11 }
            S.ActionPill {
                objectName: "catalog-pill-large"
                theme: buttons.theme; text: qsTr("Save look"); icon.name: S.Icons.save
                implicitHeight: 56; leftPadding: 24; rightPadding: 24; font.pixelSize: 16
                onClicked: buttons.acted("Large pill clicked · preview only")
            }
        }
        ColumnLayout {
            spacing: 10
            C.Label { text: qsTr("Text only · Standard (42 px)"); color: buttons.theme.mutedColor; font.pixelSize: 11 }
            Item {
                implicitWidth: textOnly.implicitWidth; implicitHeight: 56
                S.ActionPill {
                    id: textOnly; objectName: "catalog-pill-text"
                    anchors.verticalCenter: parent.verticalCenter
                    theme: buttons.theme; text: qsTr("Continue")
                    onClicked: buttons.acted("Text-only pill clicked · preview only")
                }
            }
        }
        ColumnLayout {
            spacing: 10
            C.Label { text: qsTr("Selected · Standard (42 px)"); color: buttons.theme.mutedColor; font.pixelSize: 11 }
            Item {
                implicitWidth: selected.implicitWidth; implicitHeight: 56
                S.ActionPill {
                    id: selected; objectName: "catalog-pill-selected"
                    anchors.verticalCenter: parent.verticalCenter
                    theme: buttons.theme; text: checked ? qsTr("Selected") : qsTr("Select")
                    icon.name: checked ? "checkmark-symbolic" : ""
                    checkable: true; checked: true
                    onClicked: buttons.acted(checked ? "Pill selected · preview only" : "Pill deselected · preview only")
                }
            }
        }
    }
    C.Label { text: qsTr("ActionPill · Navigation · Icon + text"); color: buttons.theme.mutedColor; Layout.topMargin: 8 }
    Flow {
        Layout.fillWidth: true; spacing: 8
        Repeater {
            model: buttons.directions.concat([
                {key:"all", label:qsTr("All Settings"), icon:"view-grid"},
                {key:"related", label:qsTr("Related settings"), icon:S.Icons.related}
            ])
            S.ActionPill {
                required property var modelData
                objectName: "catalog-pill-nav-" + modelData.key
                theme: buttons.theme; text: modelData.label; icon.name: modelData.icon
                onClicked: buttons.acted(modelData.label + " navigation clicked · preview only")
            }
        }
    }
    C.Label { text: qsTr("ActionPill · Navigation · Icon only"); color: buttons.theme.mutedColor; Layout.topMargin: 8 }
    Flow {
        Layout.fillWidth: true; spacing: 8
        Repeater {
            model: buttons.directions
            S.ActionPill {
                required property var modelData
                objectName: "catalog-pill-nav-icon-" + modelData.key
                theme: buttons.theme; icon.name: modelData.icon
                implicitWidth: 64
                Accessible.name: modelData.label
                C.ToolTip.visible: hovered || visualFocus
                C.ToolTip.text: modelData.label
                C.ToolTip.delay: 500
                onClicked: buttons.acted(modelData.label + " icon navigation clicked · preview only")
            }
        }
    }
    C.Label { text: "NavigationItem · PillHighlight"; color: buttons.theme.mutedColor; Layout.topMargin: 8 }
    ColumnLayout {
        Layout.fillWidth: true; Layout.maximumWidth: 360; spacing: 3
        Repeater {
            model: [
                {key:"home", label:qsTr("Home"), icon:S.Icons.home},
                {key:"quick", label:qsTr("Quick Settings"), icon:"preferences-desktop"},
                {key:"appearance", label:qsTr("Appearance"), icon:""}
            ]
            S.NavigationItem {
                required property var modelData
                objectName: "catalog-pill-page-" + modelData.key
                Layout.fillWidth: true
                theme: buttons.theme; text: modelData.label
                icon.name: modelData.icon
                icon.source: modelData.key === "appearance" ? Qt.resolvedUrl("appearance.svg") : ""
                highlighted: buttons.currentPage === modelData.key
                onClicked: {
                    buttons.currentPage = modelData.key;
                    buttons.acted(modelData.label + " page selected · preview only");
                }
            }
        }
    }

}
