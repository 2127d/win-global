// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import org.kde.kirigami as K
Rectangle {
    id: root
    objectName: "settingsOverview"
    color: appearancePreview.canvasColor
    bottomRightRadius: root.LayoutMirroring.enabled ? 0 : 20
    bottomLeftRadius: root.LayoutMirroring.enabled ? 20 : 0
    LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true
    readonly property bool isCategory: navigation.query.length === 0 && navigation.selectedGroup !== "home" && navigation.selectedGroup !== "all" && navigation.selectedGroup !== "appearance"
    readonly property bool isAppearance: navigation.selectedGroup === "appearance" && navigation.query.length === 0
    AppearanceHub { anchors.fill:parent; anchors.margins:16; anchors.leftMargin:moduleActions.pageLeadingInset; visible:root.isAppearance }
    HubHome { anchors.fill: parent; anchors.margins: 14; anchors.leftMargin: moduleActions.pageLeadingInset; visible: navigation.home }
    Loader {
        anchors.fill: parent; anchors.margins: 16; anchors.leftMargin: moduleActions.pageLeadingInset
        active: root.isCategory; visible: active
        sourceComponent: Component { CategoryOverview {} }
    }
    C.ScrollView {
        visible:!root.isAppearance && !navigation.home && !root.isCategory
        id: scroll
        anchors.fill: parent; anchors.margins: 24; anchors.leftMargin: moduleActions.pageLeadingInset
        contentWidth: availableWidth
        C.ScrollBar.horizontal.policy: C.ScrollBar.AlwaysOff
        ColumnLayout {
            width: scroll.availableWidth
            spacing: 18
            RowLayout {
                Layout.fillWidth: true; spacing: 16
                HubIcon { symbol: navigation.query.length ? "search" : navigation.selectedGroup === "all" ? "all" : (navigation.groups.find(g => g.id === navigation.selectedGroup)?.glyph || "home"); implicitWidth: 42; implicitHeight: 42 }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 6
                    K.Heading { Layout.fillWidth: true; text: navigation.home ? i18n("Home") : navigation.title; level: 1; font.weight: Font.DemiBold; font.pointSize: K.Theme.defaultFont.pointSize * 1.9; wrapMode: Text.WordWrap }
                    C.Label { Layout.fillWidth: true; text: root.isAppearance ? i18n("A coordinated desktop, with every detail still in reach.") : navigation.description; wrapMode: Text.WordWrap; opacity: .75 }
                }
            }
            C.Label { visible: !navigation.home && !root.isAppearance && !root.isCategory; text: navigation.query.length ? i18n("%1 matching settings", navigation.entries.length) : i18n("All %1 settings in this section", navigation.entries.length); font.bold: true }
            GridLayout {
                id: entries
                objectName: "settingsResults"
                visible: !navigation.home && !root.isCategory && !root.isAppearance
                Layout.fillWidth: true
                columns: width > 650 ? 2 : 1; columnSpacing: 10; rowSpacing: 10
                Repeater {
                    model: navigation.home || root.isCategory ? [] : navigation.entries
                    C.AbstractButton {
                        id: row
                        required property var modelData
                        Layout.fillWidth: true; Layout.minimumWidth: 0
                        implicitHeight: Math.max(76, contentItem.implicitHeight + 24); padding: 12; hoverEnabled: true
                        Accessible.name: modelData.name
                        Accessible.description: modelData.description
                        onClicked: navigation.open(modelData.id)
                        background: HubPanel { radius: 14; emphasized: row.activeFocus; tint: row.hovered ? .63 : .31 }
                        contentItem: RowLayout {
                            spacing: 12
                            K.Icon { source: row.modelData.icon; implicitWidth: 26; implicitHeight: 26 }
                            ColumnLayout { Layout.fillWidth: true; spacing: 4
                                C.Label { Layout.fillWidth: true; text: row.modelData.name; font.weight: Font.DemiBold; wrapMode: Text.WordWrap }
                                C.Label { Layout.fillWidth: true; text: row.modelData.description || row.modelData.groupName; wrapMode: Text.WordWrap; opacity: .7; font.pointSize: K.Theme.smallFont.pointSize }
                            }
                            K.Badge { visible: row.modelData.changedFromDefault && systemsettings.defaultsIndicatorsVisible; Layout.preferredWidth: 8; Layout.preferredHeight: 8; type: K.Badge.Type.Warning }
                            K.Icon { source: root.LayoutMirroring.enabled ? "go-previous" : "go-next"; implicitWidth: 16; implicitHeight: 16; opacity: .65 }
                        }
                    }
                }
            }
            C.Label { visible: !navigation.home && !navigation.entries.length; text: i18n("No matching settings. Try another search."); Layout.fillWidth: true; wrapMode: Text.WordWrap }
            C.Label { visible: navigation.home; text: i18n("%1 settings · One searchable catalog", navigation.catalog.length); opacity: .65; Layout.fillWidth: true; wrapMode: Text.WordWrap }
        }
    }
}
