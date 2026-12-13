// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQml.Models
import org.sequoia.components 1.0 as S
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

HubPanel {
    id: root
    objectName: "settingsNavigationSidebar"
    readonly property real headerHeight: 60
    property S.Theme iconTheme: AppearanceLibraryTheme {}
    readonly property color sidebarText: Kirigami.Theme.textColor
    implicitWidth: Math.max(256, Kirigami.Units.gridUnit * 14)
    implicitHeight: 640
    tint: .86
    radius: 20
    LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true

    component NavigationLink: S.NavigationItem {
        id: link
        property string symbol: "settings"
        contentItem: RowLayout {
            spacing: 12
            layoutDirection: link.mirrored ? Qt.RightToLeft : Qt.LeftToRight
            HubIcon { symbol: link.symbol; implicitWidth: 20; implicitHeight: 20; color: link.theme.textColor }
            QQC2.Label { Layout.fillWidth: true; text: link.text; color: link.theme.textColor; font: link.font; elide: Text.ElideRight }
        }
    }

    Shortcut { sequence: "Ctrl+F"; onActivated: searchField.forceActiveFocus() }
    Shortcut { sequence: "Alt+Left"; onActivated: navigation.back() }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: S.Tokens.controlHeight
            HubIcon {
                objectName: "settingsHeaderIcon"
                symbol: "settings"
                Layout.preferredWidth: 28; Layout.preferredHeight: 28
                Layout.alignment: Qt.AlignVCenter
                Accessible.ignored: true
            }
            QQC2.Label { text: i18n("System Settings"); font.weight: Font.DemiBold; font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.05; Layout.fillWidth: true }

        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Kirigami.SearchField {
                id: searchField
                objectName: "settingsSearch"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.minimumHeight: S.Tokens.controlHeight
                Layout.maximumHeight: S.Tokens.controlHeight
                implicitHeight: S.Tokens.controlHeight
                background: HubPanel { radius: 21; tint: .30; emphasized: searchField.activeFocus }
                placeholderText: i18n("Search settings…")
                Accessible.name: placeholderText
                onTextChanged: {
                    if (text !== navigation.query && !navigation.search(text)) text = navigation.query;
                }
                Connections {
                    target: navigation
                    function onChanged() { if (searchField.text !== navigation.query) searchField.text = navigation.query; }
                }
            }
            S.CircleButton {
                id: showMenuButton
                objectName: "settingsShowMenu"
                property alias menu: sidebarMenu
                Layout.alignment: Qt.AlignVCenter
                Layout.minimumWidth: searchField.height
                Layout.maximumWidth: searchField.height
                Layout.minimumHeight: searchField.height
                Layout.maximumHeight: searchField.height
                theme: root.iconTheme
                label: i18n("Show menu")
                icon.name: "application-menu"
                down: pressed || sidebarMenu.visible
                QQC2.ToolTip.visible: (hovered || visualFocus) && !sidebarMenu.visible
                onClicked: sidebarMenu.visible ? sidebarMenu.close() : sidebarMenu.open()
                Accessible.role: Accessible.ButtonMenu
                AppearancePopupMenu {
                    id: sidebarMenu
                    objectName: "settingsShowMenuPopup"
                    trigger: showMenuButton
                    backdropItem: root
                    Instantiator {
                        model: ["highlight_changes", "show_irrelevant_modules", "report_bug_in_current_module",
                                "help_report_bug", "help_contents", "help_about_app", "help_about_kde"]
                        delegate: AppearancePillMenuItem {
                            required property string modelData
                            property var nativeAction: systemsettings.action(modelData)
                            objectName: "settingsAction-" + modelData
                            visible: !!nativeAction && nativeAction.visible
                            height: visible ? implicitHeight : 0
                            enabled: !!nativeAction && nativeAction.enabled
                            text: nativeAction ? nativeAction.text.replace(/&&/g, "\u0000").replace(/&/g, "").replace(/\u0000/g, "&") : ""
                            checkable: !!nativeAction && nativeAction.checkable
                            checked: !!nativeAction && nativeAction.checked
                            onTriggered: if (nativeAction) nativeAction.trigger()
                        }
                        onObjectAdded: function(index, object) { sidebarMenu.insertItem(index, object); }
                        onObjectRemoved: function(index, object) { sidebarMenu.removeItem(object); }
                    }
                }
            }
        }
        QQC2.Button {
            objectName: "settingsBack"
            Layout.fillWidth: true
            visible: navigation.moduleOpen || !navigation.home
            flat: true
            text: navigation.moduleOpen ? i18n("Back to overview") : i18n("Back to home")
            icon.name: root.LayoutMirroring.enabled ? "go-next" : "go-previous"
            onClicked: navigation.back()
        }
        NavigationLink {
            objectName: "settingsHome"
            theme: root.iconTheme
            Layout.fillWidth: true
            Layout.minimumHeight: searchField.height
            Layout.maximumHeight: searchField.height
            text: i18n("Home")
            symbol: "home"
            highlighted: navigation.home && !navigation.moduleOpen
            onClicked: navigation.browse("home")
        }
        NavigationLink {
            objectName: "settingsQuick"
            theme: root.iconTheme
            Layout.fillWidth: true
            Layout.minimumHeight: searchField.height
            Layout.maximumHeight: searchField.height
            visible: navigation.catalog.some(entry => entry.id === "kcm_landingpage")
            text: i18n("Quick Settings")
            symbol: "sliders"
            highlighted: navigation.moduleOpen && navigation.currentModule === "kcm_landingpage"
            description: i18n("Light and dark themes and common settings")
            onClicked: navigation.open("kcm_landingpage")
        }
        QQC2.Label {
            text: i18n("SETTINGS"); color: root.iconTheme.mutedColor; font: Kirigami.Theme.smallFont
            Layout.leftMargin: 12; Layout.topMargin: 16; Layout.bottomMargin: 4
        }
        QQC2.ScrollView {
            id: categoryScroll
            objectName: "settingsCategoryScroll"
            property ScrollEdgeFade edgeFade: ScrollEdgeFade {
                objectName: "settingsCategoryFade"
                viewport: categoryScroll.contentItem
            }
            padding: 0
            background: null
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff
            ColumnLayout {
                width: categoryScroll.availableWidth
                spacing: 3
                Repeater {
                    model: navigation.groups
                    NavigationLink {
                        required property var modelData
                        theme: root.iconTheme
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.minimumHeight: searchField.height
                        Layout.maximumHeight: searchField.height
                        text: modelData.name
                        symbol: modelData.glyph
                        highlighted: navigation.selectedGroup === modelData.id && navigation.query.length === 0
                            && !(navigation.moduleOpen && navigation.currentModule === "kcm_landingpage")
                        description: modelData.description
                        onClicked: navigation.browse(modelData.id)
                    }
                }
            }
        }
        Item { Layout.fillWidth: true; implicitHeight: 1 }
        AppearanceActionPill {
            objectName: "settingsAccount"
            id: settingsAccount
            Layout.fillWidth: true
            text: navigation.userName
            Accessible.name: i18n("%1 — Account menu", navigation.userName)
            contentItem: RowLayout {
                spacing: 10
                Kirigami.Icon { source: "user-identity-symbolic"; fallback: "user-identity"; implicitWidth: 22; implicitHeight: 22 }
                QQC2.Label { Layout.fillWidth: true; text: navigation.userName; elide: Text.ElideRight }
                Kirigami.Icon { source: "arrow-down"; implicitWidth: 14; implicitHeight: 14 }
            }
            onClicked: accountMenu.visible ? accountMenu.close() : accountMenu.open()
            AppearancePopupMenu {
                id: accountMenu; objectName: "settingsAccountMenu"
                trigger: settingsAccount; backdropItem: root
                HubMenuItem { text: i18n("Account settings"); icon.name: "user-identity"; onTriggered: Qt.callLater(navigation.open, "kcm_users") }
                HubMenuItem { text: i18n("All Settings"); icon.name: "view-grid"; onTriggered: Qt.callLater(navigation.browse, "all") }
            }
        }
    }
}
