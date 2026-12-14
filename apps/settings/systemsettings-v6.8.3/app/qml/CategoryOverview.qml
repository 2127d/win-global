// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import org.kde.kirigami as K
import org.sequoia.components 1.0 as S

Item {
    id: page
    objectName: "categoryOverview"
    property string group: navigation.selectedGroup
    property S.Theme theme: AppearanceLibraryTheme {}
    function entry(id) { return navigation.entries.find(e => e.id === id); }
    function section(title, ids) { return {title: title, entries: ids.map(id => entry(id)).filter(e => e !== undefined)}; }
    readonly property var structure: ({
        desktop: [
            section(i18n("Everyday controls"), ["kcm_workspace", "kcm_componentchooser", "kcm_notifications", "kcm_keys"]),
            section(i18n("Workspaces & multitasking"), ["kcm_kwin_virtualdesktops", "kcm_activities", "kcm_kwintabbox", "kcm_kwinscreenedges", "kcm_kwintouchscreen"]),
            section(i18n("Windows & effects"), ["kcm_kwinoptions", "kcm_kwinrules", "kcm_kwin_effects", "kcm_kwin_scripts"]),
            section(i18n("Search & files"), ["kcm_plasmasearch", "kcm_baloofile", "kcm_filetypes", "kcm_cddb"]),
            section(i18n("Startup & sessions"), ["kcm_autostart", "kcm_smserver"])
        ],
        devices: [
            section(i18n("Displays & sound"), ["kcm_kscreen", "kcm_pulseaudio", "kcm_nightlight", "kcm_nighttime"]),
            section(i18n("Keyboard & pointer"), ["kcm_keyboard", "kcm_mouse", "kcm_touchpad", "kcm_plasmakeyboard", "kcm_virtualkeyboard", "kcm_virtualkeyboard_wayland"]),
            section(i18n("Connected devices"), ["kcm_bluetooth", "kcm_printer_manager", "kcm_bolt", "kcm_kamera"]),
            section(i18n("Touch & controllers"), ["kcm_tablet", "kcm_touchscreen", "kcm_gamecontroller"]),
            section(i18n("Removable media"), ["kcm_device_automounter", "kcm_solid_actions", "kcm_audiocd"])
        ],
        network: [
            section(i18n("Internet access"), ["kcm_networkmanagement", "kcm_netpref", "kcm_proxy"]),
            section(i18n("Accounts & services"), ["kcm_kaccounts", "kcm_push_notifications", "kcm_webshortcuts"]),
            section(i18n("Sharing"), ["kcm_krdpserver"])
        ],
        power: [section(i18n("Energy & sleep"), ["kcm_powerdevilprofilesconfig", "kcm_energyinfo"])],
        system: [
            section(i18n("Accounts & system information"), ["kcm_users", "kcm_about-distro"]),
            section(i18n("Language & time"), ["kcm_regionandlang", "kcm_clock", "kcm_spellchecking"]),
            section(i18n("Updates & services"), ["kcm_updates", "kcm_kded", "kcm_qtquicksettings"]),
            section(i18n("Personal preferences"), ["kcm_desktoppaths", "kcm_landingpage"])
        ],
        accessibility: [section(i18n("Assistive tools"), ["kcm_access"])],
        privacy: [
            section(i18n("Locking & sign-in"), ["kcm_screenlocker", "kcm_plasmalogin", "kcm_kwallet5"]),
            section(i18n("Application access"), ["kcm_app-permissions", "kcm_kwinxwayland", "kcm_firewall"]),
            section(i18n("History & feedback"), ["kcm_recentFiles", "kcm_feedback"])
        ]
    })
    readonly property var sections: {
        const listed = (structure[group] || []).filter(s => s.entries.length > 0);
        const used = new Set(listed.reduce((ids, s) => ids.concat(s.entries.map(e => e.id)), []));
        const other = navigation.entries.filter(e => !used.has(e.id));
        return other.length ? listed.concat([{title: i18n("More settings"), entries: other}]) : listed;
    }
    function glyph(id) {
        const map = {
            kcm_users:"system", "kcm_about-distro":"info", kcm_kwallet5:"wallet", kcm_screenlocker:"lock", kcm_plasmalogin:"login",
            kcm_regionandlang:"language", kcm_clock:"clock", kcm_spellchecking:"check", kcm_updates:"refresh", kcm_kded:"settings-solid",
            kcm_qtquicksettings:"chip", kcm_kscreen:"screen", kcm_pulseaudio:"sound", kcm_nightlight:"eye", kcm_nighttime:"clock",
            kcm_keyboard:"keyboard", kcm_mouse:"mouse", kcm_touchpad:"pointer", kcm_bluetooth:"bluetooth", kcm_networkmanagement:"network",
            kcm_netpref:"network", kcm_proxy:"shield", kcm_krdpserver:"screen", kcm_kaccounts:"system", kcm_push_notifications:"bell",
            kcm_webshortcuts:"search", kcm_notifications:"bell", kcm_componentchooser:"desktop", kcm_keys:"keyboard", kcm_kwin_effects:"sparkles",
            kcm_powerdevilprofilesconfig:"battery", kcm_energyinfo:"gauge", kcm_access:"accessibility", kcm_desktoppaths:"folder",
            kcm_recentFiles:"clock", kcm_feedback:"info", kcm_landingpage:"sliders", kcm_workspace:"sliders", kcm_activities:"workspace",
            kcm_kwin_virtualdesktops:"workspace", kcm_kwintabbox:"workspace", kcm_kwinscreenedges:"screen", kcm_kwintouchscreen:"pointer",
            kcm_kwinoptions:"workspace", kcm_kwinrules:"settings-solid", kcm_kwin_scripts:"settings-solid", kcm_plasmasearch:"search",
            kcm_baloofile:"search", kcm_filetypes:"folder", kcm_cddb:"sound", kcm_autostart:"power", kcm_smserver:"desktop",
            kcm_plasmakeyboard:"keyboard", kcm_virtualkeyboard:"keyboard", kcm_virtualkeyboard_wayland:"keyboard", kcm_printer_manager:"devices",
            kcm_bolt:"chip", kcm_kamera:"image", kcm_tablet:"pointer", kcm_touchscreen:"pointer", kcm_gamecontroller:"devices",
            kcm_device_automounter:"devices", kcm_solid_actions:"settings-solid", kcm_audiocd:"sound", "kcm_app-permissions":"shield",
            kcm_kwinxwayland:"shield", kcm_firewall:"shield"
        };
        return map[id] || "sliders";
    }
    function description(entry) {
        if (entry.id === "kcm_powerdevilprofilesconfig") return i18n("Power profiles, energy saving, sleep, and lid behavior");
        if (entry.id === "kcm_access") return i18n("Screen reader, visual alerts, keyboard filters, and pointer assistance");
        return entry.description || entry.name;
    }
    onGroupChanged: Qt.callLater(function() { if (scroll.contentItem) scroll.contentItem.contentY = 0; })

    ColumnLayout {
        anchors.fill: parent
        spacing: 16
        RowLayout {
            Layout.fillWidth: true; spacing: 12
            S.CircleButton {
                objectName: "categoryBack"
                theme: page.theme
                label: i18n("Back to home")
                icon.name: mirrored ? "go-next" : "go-previous"
                Layout.alignment: Qt.AlignVCenter
                onClicked: navigation.back()
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 3
                K.Heading { Layout.fillWidth: true; text: navigation.title; level: 1; font.weight: Font.DemiBold; wrapMode: Text.WordWrap }
                C.Label { Layout.fillWidth: true; text: navigation.description; color: page.theme.mutedColor; wrapMode: Text.WordWrap }
            }
        }
        C.ScrollView {
            id: scroll
            objectName: "categoryScroll"
            Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 0
            contentWidth: availableWidth
            C.ScrollBar.horizontal.policy: C.ScrollBar.AlwaysOff
            // A fixed gutter keeps the grid stable at the scrolling threshold.
            leftPadding: mirrored ? C.ScrollBar.vertical.implicitWidth : 0
            rightPadding: mirrored ? 0 : C.ScrollBar.vertical.implicitWidth
            property ScrollEdgeFade edgeFade: ScrollEdgeFade { viewport: scroll.contentItem; fadeSize: 20 }
            GridLayout {
                width: scroll.availableWidth
                columns: width >= 720 && page.sections.length > 1 ? 2 : 1
                columnSpacing: 14; rowSpacing: 18
                Repeater {
                    model: page.sections
                    ColumnLayout {
                        id: sectionColumn
                        required property var modelData
                        Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 1
                        Layout.alignment: Qt.AlignTop
                        spacing: 8
                        K.Heading { Layout.fillWidth: true; text: sectionColumn.modelData.title; level: 2; font.weight: Font.DemiBold; wrapMode: Text.WordWrap }
                        HubPanel {
                            Layout.fillWidth: true
                            implicitHeight: sectionRows.implicitHeight + 16
                            ColumnLayout {
                                id: sectionRows
                                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                anchors.margins: 8; spacing: 2
                                Repeater {
                                    model: sectionColumn.modelData.entries
                                    C.AbstractButton {
                                        id: row
                                        required property var modelData
                                        objectName: "categoryEntry-" + modelData.id
                                        Layout.fillWidth: true; Layout.minimumWidth: 0
                                        implicitHeight: Math.max(68, contentItem.implicitHeight + topPadding + bottomPadding)
                                        padding: 10; hoverEnabled: true; focusPolicy: Qt.StrongFocus
                                        Accessible.name: modelData.name
                                        Accessible.description: page.description(modelData)
                                        onClicked: Qt.callLater(navigation.open, modelData.id)
                                        background: Rectangle {
                                            radius: 10
                                            color: Qt.alpha(page.theme.accentColor, row.down ? .24 : row.hovered || row.visualFocus ? .14 : 0)
                                            border.width: row.visualFocus ? 1 : 0; border.color: page.theme.accentColor
                                        }
                                        contentItem: RowLayout {
                                            spacing: 12
                                            HubIcon { symbol: page.glyph(row.modelData.id); implicitWidth: 22; implicitHeight: 22; color: page.theme.textColor }
                                            ColumnLayout {
                                                Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 3
                                                C.Label { Layout.fillWidth: true; text: row.modelData.name; font.weight: Font.Medium; wrapMode: Text.WordWrap }
                                                C.Label {
                                                    Layout.fillWidth: true; text: page.description(row.modelData); color: page.theme.mutedColor
                                                    font: K.Theme.smallFont; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                                                }
                                            }
                                            K.Badge { visible: row.modelData.changedFromDefault && systemsettings.defaultsIndicatorsVisible; Layout.preferredWidth: 8; Layout.preferredHeight: 8; type: K.Badge.Type.Warning }
                                            K.Icon { source: row.mirrored ? "go-previous" : "go-next"; implicitWidth: 16; implicitHeight: 16; color: page.theme.mutedColor }
                                        }
                                        C.ToolTip.visible: hovered
                                        C.ToolTip.text: page.description(modelData)
                                        C.ToolTip.delay: K.Units.toolTipDelay
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
