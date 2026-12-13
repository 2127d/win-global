// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import org.kde.kirigami as K
import org.sequoia.components 1.0 as S

Item {
    id: root
    objectName: "settingsHomePage"
    property S.Theme theme: AppearanceLibraryTheme {}
    readonly property var settings: homePreferences ? homePreferences.globalsSettings : null
    function setPreference(name, value) {
        if (!settings || settings.isImmutable(name)) return;
        settings[name] = value;
        homePreferences.save();
    }
    function selectMode(packageId, automatic) {
        if (!settings || settings.isImmutable("automaticLookAndFeel") || settings.isImmutable("lookAndFeelPackage")) return;
        settings.automaticLookAndFeel = automatic;
        if (!automatic) settings.lookAndFeelPackage = packageId;
        homePreferences.save();
    }
    readonly property var pinnedIds: navigation.pinnedEntries.map(e => e.id)
    readonly property string updateIcon: homeUpdates.state === "restart" ? "system-reboot"
        : homeUpdates.state === "current" ? "emblem-ok-symbolic" : "system-software-update"
    readonly property string materialName: appearancePreview.activeMaterial === "glass" ? i18n("Liquid Glass")
        : appearancePreview.activeMaterial === "transparent" ? i18n("Transparent") : i18n("Solid")
    function openModule(id) { Qt.callLater(navigation.open, id); }
    onVisibleChanged: if (visible) Qt.callLater(function() { if (scroll.contentItem) scroll.contentItem.contentY = 0; })
    function pinSymbol(entry) {
        const symbols = {kcm_screenlocker:"lock", kcm_kscreen:"screen", kcm_pulseaudio:"sound", kcm_powerdevilprofilesconfig:"battery",
            kcm_wallpaper:"palette", kcm_bluetooth:"bluetooth", kcm_users:"system", kcm_keys:"keyboard"};
        const group = navigation.groups.find(g => g.id === entry.group);
        return symbols[entry.id] || (group ? group.glyph : "settings");
    }
    Binding { target: homeUpdates; property: "active"; value: root.visible && navigation.home && !navigation.moduleOpen }

    C.ScrollView {
        id: scroll; objectName: "homeScroll"
        anchors.fill: parent
        contentWidth: availableWidth
        C.ScrollBar.horizontal.policy: C.ScrollBar.AlwaysOff
        C.ScrollBar.vertical.policy: C.ScrollBar.AsNeeded
        property ScrollEdgeFade edgeFade: ScrollEdgeFade { viewport: scroll.contentItem; fadeSize: 24 }
        ColumnLayout {
            width: scroll.availableWidth
            spacing: 14
            RowLayout {
                Layout.fillWidth: true; spacing: 8
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 4
                    K.Heading { text: i18n("Home"); level: 1; font.weight: Font.DemiBold }
                    C.Label { text: i18n("Your desktop and everyday preferences."); color: root.theme.mutedColor; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                }
                S.CircleButton {
                    id: more; objectName: "homeMore"; theme: root.theme
                    label: i18n("Home options"); icon.name: "view-more-symbolic"
                    onClicked: homeMenu.visible ? homeMenu.close() : homeMenu.open()
                    AppearancePopupMenu {
                        id: homeMenu; objectName: "homeOptionsMenu"; trigger: more; backdropItem: root
                        HubMenuItem { text: i18n("Edit pins…"); icon.name: "window-pin"; onTriggered: pinsDialog.open() }
                        HubMenuItem { objectName: "homeRememberRecent"; text: i18n("Remember recently visited settings"); checkable: true; checked: navigation.rememberRecent; onTriggered: navigation.rememberRecent = checked }
                        HubMenuItem { objectName: "homeClearRecent"; text: i18n("Clear recently visited settings"); icon.name: "edit-clear-history"; enabled: navigation.recentEntries.length > 0; onTriggered: navigation.clearRecent() }
                        C.MenuSeparator {}
                        HubMenuItem { text: i18n("All Settings"); icon.name: "view-grid"; onTriggered: Qt.callLater(navigation.browse, "all") }
                    }
                }
            }
            GridLayout {
                id: hero; objectName: "homeHero"
                Layout.fillWidth: true; columns: width >= 650 ? 2 : 1; columnSpacing: 10; rowSpacing: 10
                HubPanel {
                    objectName: "homeAppearanceCard"
                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumWidth: 0; Layout.preferredWidth: 2
                    implicitHeight: appearanceColumn.implicitHeight + 28
                    ColumnLayout {
                        id: appearanceColumn
                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 14
                        spacing: 10
                        RowLayout {
                            Layout.fillWidth: true
                            K.Heading { text: i18n("Theme"); level: 2; font.weight: Font.DemiBold; Layout.fillWidth: true }
                            C.Label { text: root.materialName; color: root.theme.mutedColor }
                        }
                        Loader {
                            Layout.fillWidth: true
                            active: root.settings !== null
                            sourceComponent: HomeThemeSelector {
                                backdropItem: root
                                theme: root.theme; settings: root.settings
                                onSelectMode: (packageId, automatic) => root.selectMode(packageId, automatic)
                                onAssignTheme: (setting, packageId) => root.setPreference(setting, packageId)
                            }
                        }
                        C.Label { visible: !root.settings; text: i18n("Theme controls are unavailable."); Layout.fillWidth: true; wrapMode: Text.WordWrap }
                        Flow {
                            Layout.fillWidth: true; spacing: 8
                            AppearanceActionPill {
                                id: customize; objectName: "homeCustomize"; text: i18n("Customize"); icon.name: "configure-symbolic"
                                onClicked: customizeMenu.visible ? customizeMenu.close() : customizeMenu.open()
                                AppearancePopupMenu {
                                    id: customizeMenu; objectName: "homeCustomizeMenu"; trigger: customize; backdropItem: root
                                    HubMenuItem { text: i18n("Appearance & saved looks"); icon.name: "preferences-desktop-theme"; onTriggered: Qt.callLater(navigation.browse, "appearance") }
                                    HubMenuItem { text: i18n("Wallpaper"); icon.name: "preferences-desktop-wallpaper"; onTriggered: root.openModule("kcm_wallpaper") }
                                    HubMenuItem { text: i18n("Lock Screen"); icon.name: "system-lock-screen"; onTriggered: root.openModule("kcm_screenlocker") }
                                    HubMenuItem { text: i18n("Colors"); icon.name: "preferences-desktop-color"; onTriggered: root.openModule("kcm_colors") }
                                    HubMenuItem { text: i18n("Icons"); icon.name: "preferences-desktop-icons"; onTriggered: root.openModule("kcm_icons") }
                                    HubMenuItem { text: i18n("Cursors"); icon.name: "preferences-desktop-cursors"; onTriggered: root.openModule("kcm_cursortheme") }
                                    C.MenuSeparator {}
                                    HubMenuItem { objectName: "homePreviewDesktop"; text: i18n("Preview current desktop…"); icon.name: "video-display"; onTriggered: desktopDialog.open() }
                                    HubMenuItem { text: i18n("Refresh desktop preview"); icon.name: "view-refresh"; onTriggered: desktopRenderer.refresh() }
                                }
                            }
                            AppearanceActionPill { objectName: "homeWallpaper"; text: i18n("Wallpaper"); icon.name: "image-x-generic-symbolic"; onClicked: root.openModule("kcm_wallpaper") }
                        }
                        C.Label { text: i18n("Changes apply automatically"); color: root.theme.mutedColor; font: K.Theme.smallFont; Layout.fillWidth: true }
                    }
                }
                HubPanel {
                    objectName: "homeUpdatesCard"
                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumWidth: 0; Layout.preferredWidth: 1
                    implicitHeight: updateColumn.implicitHeight + 28
                    ColumnLayout {
                        id: updateColumn; anchors.fill: parent; anchors.margins: 14; spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            HubIcon { symbol: homeUpdates.state === "current" ? "check" : "refresh"; implicitWidth: 28; implicitHeight: 28; color: homeUpdates.state === "available" || homeUpdates.state === "restart" ? K.Theme.neutralTextColor : root.theme.accentColor }
                            Item { Layout.fillWidth: true }
                            S.CircleButton {
                                id: updateMore; objectName: "homeUpdatesMore"; theme: root.theme; label: i18n("Update options"); icon.name: "view-more-symbolic"
                                onClicked: updateMenu.visible ? updateMenu.close() : updateMenu.open()
                                AppearancePopupMenu {
                                    id: updateMenu; objectName: "homeUpdatesMenu"; trigger: updateMore; backdropItem: root
                                    HubMenuItem { text: i18n("Refresh status"); icon.name: "view-refresh"; enabled: !homeUpdates.refreshing; onTriggered: homeUpdates.refresh() }
                                    HubMenuItem { text: i18n("Check in Discover…"); icon.name: "system-software-update"; enabled: homeUpdates.available; onTriggered: homeUpdates.openUpdater() }
                                }
                            }
                        }
                        K.Heading { objectName: "homeUpdateSummary"; Layout.fillWidth: true; text: homeUpdates.summary; level: 2; font.weight: Font.DemiBold; wrapMode: Text.WordWrap }
                        C.Label { Layout.fillWidth: true; text: homeUpdates.detail; color: root.theme.mutedColor; wrapMode: Text.WordWrap }
                        C.Label { visible: homeUpdates.error.length > 0; text: homeUpdates.error; Layout.fillWidth: true; wrapMode: Text.WordWrap; color: K.Theme.negativeTextColor }
                        Item { Layout.fillHeight: true; implicitHeight: 8 }
                        C.Label { Layout.fillWidth: true; text: homeUpdates.refreshing ? i18n("Reading update status…") : homeUpdates.state === "unknown" ? i18n("Status unavailable") : i18n("Reported by Discover"); color: root.theme.mutedColor; font: K.Theme.smallFont; wrapMode: Text.WordWrap }
                        AppearanceActionPill { objectName: "homeReviewUpdates"; text: homeUpdates.state === "available" ? i18n("Review updates") : i18n("View details"); icon.name: "go-next"; onClicked: updatesDialog.open() }
                    }
                }
            }
            HubPanel {
                objectName: "homeBehaviorCard"
                Layout.fillWidth: true
                visible: root.settings !== null
                implicitHeight: behaviorLoader.implicitHeight + 28
                Loader {
                    id: behaviorLoader
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 14
                    active: root.settings !== null
                    sourceComponent: HomeBehaviorControls {
                        theme: root.theme; settings: root.settings
                        onSetPreference: (name, value) => root.setPreference(name, value)
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    K.Heading { text: i18n("Pinned settings"); level: 2; font.weight: Font.DemiBold; Layout.fillWidth: true }
                    AppearanceActionPill { objectName: "homeEditPins"; text: i18n("Edit pins"); icon.name: "window-pin"; onClicked: pinsDialog.open() }
                }
                GridLayout {
                    objectName: "homePins"; Layout.fillWidth: true; columns: width >= 640 ? 4 : width >= 360 ? 2 : 1
                    uniformCellWidths: true; columnSpacing: 8; rowSpacing: 8
                    Repeater {
                        model: navigation.pinnedEntries
                        C.AbstractButton {
                            id: pin; required property var modelData; objectName: "homePin-" + modelData.id
                            Layout.fillWidth: true; Layout.minimumWidth: 0
                            implicitHeight: Math.max(78, contentItem.implicitHeight + 20); padding: 10; hoverEnabled: true
                            Accessible.name: modelData.name
                            onClicked: root.openModule(modelData.id)
                            background: HubPanel { tint: pin.down ? .8 : pin.hovered ? .65 : .40; emphasized: pin.visualFocus }
                            contentItem: ColumnLayout {
                                spacing: 6
                                HubIcon { objectName: "homePinSymbol-" + pin.modelData.id; symbol: root.pinSymbol(pin.modelData); implicitWidth: 24; implicitHeight: 24; Layout.alignment: Qt.AlignHCenter; color: root.theme.textColor }
                                C.Label { Layout.fillWidth: true; text: pin.modelData.name; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap }
                            }
                        }
                    }
                }
                C.Label { visible: navigation.pinnedEntries.length === 0; text: i18n("Pin settings here for quick access."); color: root.theme.mutedColor; Layout.fillWidth: true; wrapMode: Text.WordWrap }
            }
            ColumnLayout {
                objectName: "homeRecent"
                visible: navigation.rememberRecent
                Layout.fillWidth: true; spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    K.Heading { text: i18n("Recently viewed settings pages"); level: 2; font.weight: Font.DemiBold; Layout.fillWidth: true; Layout.minimumWidth: 0; wrapMode: Text.WordWrap }
                    AppearanceActionPill { objectName: "homeClearViewed"; text: i18n("Clear history"); icon.name: "edit-clear-history"; enabled: navigation.recentEntries.length > 0; onClicked: navigation.clearRecent() }
                }
                Flow {
                    id: recentPages; objectName: "homeRecentPages"
                    Layout.fillWidth: true; spacing: 8
                    Repeater {
                        model: navigation.recentEntries
                        C.AbstractButton {
                            id: recentPage; required property var modelData
                            objectName: "homeRecentPage-" + modelData.id
                            padding: 10; hoverEnabled: true
                            implicitWidth: Math.min(recentPages.width, Math.max(pageName.implicitWidth, pageDescription.implicitWidth) + 75)
                            implicitHeight: contentItem.implicitHeight + topPadding + bottomPadding
                            Accessible.name: modelData.name; Accessible.description: modelData.description
                            onClicked: root.openModule(modelData.id)
                            background: Item {
                                HubPanel { anchors.fill: parent; radius: 12 }
                                Rectangle {
                                    objectName: "homeRecentHighlight-" + recentPage.modelData.id
                                    anchors.fill: parent; radius: 12
                                    color: Qt.alpha(root.theme.accentColor, recentPage.down ? .25 : recentPage.visualFocus ? .20 : recentPage.hovered ? .14 : 0)
                                    border.width: recentPage.visualFocus ? 1 : 0
                                    border.color: Qt.alpha(root.theme.accentColor, .55)
                                }
                            }
                            contentItem: RowLayout {
                                spacing: 8
                                HubIcon { symbol: root.pinSymbol(recentPage.modelData); implicitWidth: 25; implicitHeight: 25; color: root.theme.mutedColor }
                                ColumnLayout {
                                    Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 4
                                    C.Label { id: pageName; text: recentPage.modelData.name; Layout.fillWidth: true; wrapMode: Text.WordWrap; font.weight: Font.Medium }
                                    C.Label { id: pageDescription; text: recentPage.modelData.description || recentPage.modelData.groupName; color: root.theme.mutedColor; Layout.fillWidth: true; wrapMode: Text.WordWrap; font: K.Theme.smallFont }
                                }
                                K.Icon { source: root.LayoutMirroring.enabled ? "go-previous" : "go-next"; implicitWidth: 14; implicitHeight: 14; color: root.theme.mutedColor }
                            }
                        }
                    }
                }
                C.Label {
                    objectName: "homeRecentEmpty"; visible: navigation.recentEntries.length === 0
                    Layout.fillWidth: true
                    text: i18n("Pages you visit will appear here."); color: root.theme.mutedColor; wrapMode: Text.WordWrap
                }
            }
        }
    }
    S.SurfaceDialog {
        id: desktopDialog; objectName: "homeDesktopDialog"; theme: root.theme; backdropItem: root
        title: i18n("Your current desktop")
        width: Math.min(800, parent ? parent.width - 32 : 800)
        contentItem: Item {
            implicitHeight: (desktopDialog.width - 32) / Math.max(16 / 9, desktopRenderer.aspectRatio)
            DesktopPreview { objectName: "homeDesktopPreview"; anchors.fill: parent; material: appearancePreview.activeMaterial; miniature: false }
        }
        footer: RowLayout {
            Item { Layout.fillWidth: true }
            AppearanceActionPill { text: i18n("Refresh"); icon.name: "view-refresh"; onClicked: desktopRenderer.refresh() }
            AppearanceActionPill { objectName: "homeDesktopDone"; text: i18n("Done"); onClicked: desktopDialog.close(); Layout.margins: 16 }
        }
    }
    S.SurfaceDialog {
        id: pinsDialog; objectName: "homePinsDialog"; frosted: true; theme: root.theme; backdropItem: root
        title: i18n("Choose your shortcuts"); width: Math.min(480, parent ? parent.width - 32 : 480)
        onOpened: pinSearch.forceActiveFocus()
        contentItem: ColumnLayout {
            spacing: 8
            K.SearchField { id: pinSearch; objectName: "homePinSearch"; Layout.fillWidth: true; placeholderText: i18n("Find a setting to pin…") }
            C.ScrollView {
                Layout.fillWidth: true; Layout.preferredHeight: 320; Layout.minimumHeight: 80; Layout.fillHeight: true
                contentWidth: availableWidth; C.ScrollBar.horizontal.policy: C.ScrollBar.AlwaysOff
                ListView {
                    id: pinList; clip: true
                    model: navigation.catalog.filter(e => (e.name + " " + e.groupName + " " + e.keywords).toLowerCase().includes(pinSearch.text.toLowerCase()))
                    delegate: C.CheckDelegate {
                        id: pinOption; required property var modelData; width: pinList.width
                        objectName: "homePinOption-" + modelData.id
                        text: modelData.name
                        contentItem: RowLayout {
                            spacing: 10
                            // Reserve the native checkbox indicator on its leading edge.
                            Item { implicitWidth: 30 }
                            HubIcon { symbol: root.pinSymbol(pinOption.modelData); implicitWidth: 20; implicitHeight: 20; color: root.theme.textColor }
                            C.Label { Layout.fillWidth: true; text: pinOption.modelData.name; elide: Text.ElideRight; color: root.theme.textColor }
                        }
                        checked: root.pinnedIds.includes(modelData.id)
                        onClicked: navigation.setPinned(modelData.id, checked)
                        background: S.PillHighlight { theme: root.theme; hovered: pinOption.hovered; pressed: pinOption.down; focused: pinOption.visualFocus }
                    }
                }
            }
            C.Label { visible: pinList.count === 0; text: i18n("No matching settings"); Layout.fillWidth: true }
        }
        footer: RowLayout { Item { Layout.fillWidth: true } AppearanceActionPill { objectName: "homePinsDone"; text: i18n("Done"); icon.name: "dialog-ok"; onClicked: pinsDialog.close(); Layout.margins: 16 } }
    }
    S.SurfaceDialog {
        id: updatesDialog; objectName: "homeUpdatesDialog"; frosted: true; theme: root.theme; backdropItem: root
        title: i18n("Software updates"); width: Math.min(480, parent ? parent.width - 32 : 480)
        contentItem: ColumnLayout {
            spacing: 16
            HubIcon { symbol: homeUpdates.state === "current" ? "check" : "refresh"; implicitWidth: 32; implicitHeight: 32; color: root.theme.textColor }
            K.Heading { text: homeUpdates.summary; Layout.fillWidth: true; wrapMode: Text.WordWrap; level: 2 }
            C.Label { text: homeUpdates.detail; Layout.fillWidth: true; wrapMode: Text.WordWrap }
            C.Label { text: i18n("Review available packages and installation options in Discover."); color: root.theme.mutedColor; Layout.fillWidth: true; wrapMode: Text.WordWrap }
            C.Label { visible: homeUpdates.error.length > 0; text: homeUpdates.error; Layout.fillWidth: true; wrapMode: Text.WordWrap; color: K.Theme.negativeTextColor }
        }
        footer: Flow {
            padding: 16; spacing: 8; layoutDirection: Qt.RightToLeft
            AppearanceActionPill { objectName: "homeOpenDiscover"; text: i18n("Open Discover"); icon.name: "system-software-update-symbolic"; enabled: homeUpdates.available; onClicked: homeUpdates.openUpdater() }
            AppearanceActionPill { objectName: "homeUpdatesDone"; text: i18n("Done"); onClicked: updatesDialog.close() }
        }
    }
}
