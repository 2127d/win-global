// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Window
import QtQuick.Controls as C
import QtQuick.Layouts
import org.kde.kirigami as K
import org.sequoia.components 1.0 as S
Item {
    id: sample
    readonly property bool shaderAvailable:GraphicsInfo.api !== GraphicsInfo.Software && GraphicsInfo.api !== GraphicsInfo.Unknown
    required property string material
    required property string colorMode
    property string section: "Pill"
    required property Item scene
    signal acted(string message)
    property S.Theme theme: S.Theme { material:sample.material; mode:sample.colorMode }
    property string modeChoice: colorMode
    property var colorDraft: ({ scheme:kdeColorsSnapshot.scheme, source:kdeColorsSnapshot.source, custom:kdeColorsSnapshot.custom })
    function editColor(key, value) {
        const next = Object.assign({}, colorDraft);
        next[key] = value;
        colorDraft = next;
        acted("Colors · " + key + " changed · preview only");
    }
    implicitHeight: content.implicitHeight + 48
    S.MaterialSurface {
        id: surface
        anchors.fill: parent; theme: sample.theme; backdropItem: sample.scene; radius: 22
        // Scrolling moves our ancestors, so refresh the backdrop coordinates too.
        Connections { target: sample.Window.window; function onAfterAnimating() { surface.updateOrigin(); } }
    }
    ColumnLayout {
        id: content
        x: 24; y: 24; width: parent.width - 48; spacing: 16
        component NameLabel: C.Label {
            color: sample.theme.textColor; font.pixelSize: 16; font.weight: Font.DemiBold
            Layout.fillWidth: true; wrapMode: Text.WordWrap
        }
        ColumnLayout {
            visible: sample.section === "Circle"; Layout.fillWidth: true; spacing: 16
            NameLabel { text: "CircleButton" }
            C.Label { text: qsTr("42 × 42 px · Icon actions and navigation"); color: sample.theme.mutedColor }
            Flow {
                Layout.fillWidth: true; spacing: 16
                Repeater {
                    model: [{label:qsTr("Back"),icon:S.Icons.back},{label:qsTr("Forward"),icon:S.Icons.forward},{label:qsTr("Refresh"),icon:S.Icons.refresh},{label:qsTr("Close"),icon:S.Icons.close},{label:qsTr("More options"),icon:""}]
                    ColumnLayout {
                        required property var modelData
                        spacing: 8
                        S.CircleButton {
                            Layout.alignment: Qt.AlignHCenter
                            theme: sample.theme; label: parent.modelData.label; icon.name: parent.modelData.icon
                            ellipsis: parent.modelData.icon === ""
                            onClicked: sample.acted(label + " clicked · preview only")
                        }
                        C.Label { text: parent.modelData.label; color: sample.theme.mutedColor; font.pixelSize: 11 }
                    }
                }
                ColumnLayout {
                    spacing: 8
                    S.CircleButton { Layout.alignment: Qt.AlignHCenter; theme: sample.theme; label: qsTr("Disabled refresh"); icon.name: S.Icons.refresh; enabled: false }
                    C.Label { text: qsTr("Disabled"); color: sample.theme.mutedColor; font.pixelSize: 11 }
                }
            }
        }
        NameLabel { visible: sample.section === "Pill"; text: "CheckPill · TextFieldPill · SpinPill" }
        Flow {
            visible: sample.section === "Pill"; Layout.fillWidth: true; spacing: 12
            S.CheckPill { objectName: "catalog-check-pill"; theme: sample.theme; text: qsTr("Switch to Dark Mode at Night") }
            S.TextFieldPill { objectName: "catalog-text-pill"; theme: sample.theme; placeholderText: qsTr("Theme name…") }
            S.SpinPill { objectName: "catalog-spin-pill"; theme: sample.theme; from: 1; to: 99; value: 30; Accessible.name: qsTr("Idle interval") }
        }
        NameLabel { visible: sample.section === "Circle"; text: "ColorSwatch" }
        RowLayout {
            visible: sample.section === "Circle"; spacing: 8
            property string selected: "#3daee9"
            Repeater {
                model: ["#3daee9","#e93a9a","#27ae60","#fdbc4b"]
                S.ColorSwatch {
                    required property string modelData
                    objectName: "catalog-color-swatch-"+modelData.slice(1)
                    theme: sample.theme; color: modelData; checked: parent.selected===modelData
                    onClicked: parent.selected=modelData
                }
            }
            S.ColorSwatch { theme: sample.theme; color: "#686b6f"; enabled: false; label: qsTr("Disabled color swatch") }
        }
        NameLabel { visible: sample.section === "Rounded rectangle"; text: "EventCard" }
        S.EventCard {
            visible: sample.section === "Rounded rectangle"; objectName: "catalog-event-card"
            theme: sample.theme; Layout.preferredWidth: 280
            title: qsTr("Design review"); detail: qsTr("09:00–10:00 · Work")
            onClicked: sample.acted(qsTr("Open calendar event · preview only"))
        }
        NameLabel { visible: sample.section === "Rounded rectangle"; text: "ColorSchemePreview" }
        S.ColorSchemePreview { objectName: "catalog-color-scheme-preview"; visible: sample.section === "Rounded rectangle"; theme: sample.theme; Layout.preferredWidth: 340; Layout.preferredHeight: 210 }
        NameLabel { visible: sample.section === "Rounded rectangle"; text: "ColorDialog" }
        S.ActionPill {
            objectName: "catalog-color-dialog-trigger"; visible: sample.section === "Rounded rectangle"; theme: sample.theme
            text: qsTr("Choose color…"); icon.name: "color-picker"; onClicked: catalogColorDialog.open()
        }
        S.ColorDialog {
            id: catalogColorDialog; objectName: "catalog-color-dialog"; namePrefix: "catalogColor"
            theme: sample.theme; backdropItem: sample.scene
            onAccepted: sample.acted(qsTr("Selected color: ")+String(selectedColor)+qsTr(" · preview only"))
        }
        NameLabel { visible: sample.section === "Rounded rectangle"; text: "MessagePanel" }
        Repeater {
            id: messages
            model: [
                {kind:"information",text:qsTr("This style follows your system color scheme.")},
                {kind:"success",text:qsTr("Plasma style installed successfully.")},
                {kind:"warning",text:qsTr("This change will be saved when you choose Apply.")},
                {kind:"error",text:qsTr("The style could not be installed. Choose a valid theme archive and try again.")}
            ]
            S.MessagePanel {
                required property var modelData
                property bool sampleDismissed: false
                objectName: "catalog-message-" + modelData.kind
                visible: sample.section === "Rounded rectangle" && !sampleDismissed
                Layout.fillWidth: true; Layout.maximumWidth: 520
                theme: sample.theme; severity: modelData.kind; text: modelData.text
                onDismissed: { sampleDismissed=true; sample.acted("Message dismissed · preview only"); }
            }
        }
        S.ActionPill {
            visible: sample.section === "Rounded rectangle"; theme: sample.theme; text: qsTr("Reset messages")
            onClicked: { for(let i=0;i<messages.count;++i)messages.itemAt(i).sampleDismissed=false; }
        }
        NameLabel { visible: sample.section === "Rounded rectangle"; text: "LivePreviewCard" }
        S.LivePreviewCard {
            objectName: "catalog-live-preview"; visible: sample.section === "Rounded rectangle"
            Layout.fillWidth: true; Layout.maximumWidth: 420; theme: sample.theme
            text: qsTr("Application style preview"); caption: qsTr("Live content inside a reusable selection card")
            checked: true; onClicked: sample.acted("Selected live preview · preview only")
            onActionsRequested: sample.acted("Preview actions · preview only")
            previewComponent: Component {
                ColumnLayout {
                    spacing: 12
                    C.Label { text: qsTr("Live controls"); color: sample.theme.textColor; font.bold: true }
                    S.CheckPill { theme: sample.theme; text: qsTr("Checkbox"); checked: true; Layout.fillWidth: true }
                    S.SliderPill { theme: sample.theme; value: .6; Layout.fillWidth: true }
                    S.ActionPill { theme: sample.theme; text: qsTr("Button") }
                }
            }
        }
        NameLabel { visible: sample.section === "Rounded rectangle"; text: "RoundedPreview" }
        S.RoundedPreview {
            objectName: "catalog-rounded-preview"; visible: sample.section === "Rounded rectangle"
            Layout.fillWidth: true; Layout.maximumWidth: 400; Layout.preferredHeight: 250
            theme: sample.theme; source: Qt.resolvedUrl("theme-preview-light.svg"); secondarySource: Qt.resolvedUrl("theme-preview-dark.svg")
        }
        NameLabel { visible: sample.section === "Rounded rectangle"; text: "SurfaceDialog" }
        S.ActionPill {
            objectName: "catalog-surface-dialog-trigger"; visible: sample.section === "Rounded rectangle"
            theme: sample.theme; text: qsTr("Open themed dialog"); onClicked: surfaceDialog.open()
        }
        S.SurfaceDialog {
            id: surfaceDialog; objectName: "catalog-surface-dialog"
            theme: sample.theme; backdropItem: sample.scene; title: qsTr("Apply global theme?")
            contentItem: C.Label { text: qsTr("Choose which parts of a theme to apply."); wrapMode: Text.WordWrap; color: sample.theme.textColor }
            footer: Item {
                implicitHeight: 66
                RowLayout {
                    anchors.fill: parent; anchors.margins: 12
                    Item { Layout.fillWidth: true }
                    S.ActionPill { theme: sample.theme; text: qsTr("Cancel"); onClicked: surfaceDialog.close() }
                    S.ActionPill { theme: sample.theme; text: qsTr("Apply"); onClicked: { sample.acted("Apply · preview only"); surfaceDialog.close(); } }
                }
            }
        }
        NameLabel { visible: sample.section === "Rounded rectangle"; text: "SurfaceDialog · Account actions" }
        S.ActionPill {
            objectName: "catalog-account-dialog-trigger"; visible: sample.section === "Rounded rectangle"
            theme: sample.theme; text: qsTr("Configure calendar…"); onClicked: accountDialog.open()
        }
        S.SurfaceDialog {
            id: accountDialog; objectName: "catalog-account-dialog"
            theme: sample.theme; backdropItem: sample.scene; title: qsTr("Configure Personal Calendar")
            width: Math.min(520, parent ? Math.max(0, parent.width - 32) : 520)
            dim: true
            contentItem: C.Label {
                text: qsTr("Modify or delete this account agent.")
                wrapMode: Text.WordWrap; color: sample.theme.textColor
            }
            footer: C.DialogButtonBox {
                padding: 20; spacing: 8; alignment: Qt.AlignRight; background: Item {}
                Keys.onShortcutOverride: event => { if (event.key === Qt.Key_Escape) event.accepted = true; }
                Keys.onEscapePressed: event => { event.accepted = true; accountDialog.reject(); }
                standardButtons: C.Dialog.NoButton
                onRejected: accountDialog.close()
                S.ActionPill {
                    objectName: "catalog-account-cancel"; theme: sample.theme
                    text: qsTr("Cancel"); icon.name: "dialog-cancel"
                    C.DialogButtonBox.buttonRole: C.DialogButtonBox.RejectRole
                    onClicked: accountDialog.reject()
                }
                S.ActionPill {
                    objectName: "catalog-account-modify"; theme: sample.theme
                    text: qsTr("Modify"); icon.name: "edit-entry-symbolic"
                    onClicked: { sample.acted("Modify account · preview only"); accountDialog.close(); }
                }
                S.ActionPill {
                    objectName: "catalog-account-delete"; theme: sample.theme
                    text: qsTr("Delete"); icon.name: "delete-symbolic"
                    onClicked: { sample.acted("Delete account · preview only"); accountDialog.close(); }
                }
            }
        }
        NameLabel { visible: sample.section === "Pill"; text: "SliderPill · Discrete settings" }
        S.SliderPill { objectName: "catalog-settings-slider"; visible: sample.section === "Pill"; Layout.fillWidth: true; Layout.maximumWidth: 520; theme: sample.theme; from: 0; to: 6; stepSize: 1; value: 3; showTicks: true; snapMode: C.Slider.SnapAlways; Accessible.name: qsTr("Animation speed"); onMoved: sample.acted("Animation step " + value + " · preview only") }
        NameLabel { visible: sample.section === "Rounded rectangle"; text: "ThemePreviewCard" }
        RowLayout {
            visible: sample.section === "Rounded rectangle"; Layout.fillWidth: true
            C.ButtonGroup { id: previewGroup }
            S.ThemePreviewCard { objectName: "catalog-theme-preview"; Layout.fillWidth: true; theme: sample.theme; text: qsTr("Light"); caption: qsTr("Theme preview"); previewSource: Qt.resolvedUrl("theme-preview-light.svg"); checked: true; C.ButtonGroup.group: previewGroup; onChangeRequested: sample.acted("Change theme · preview only") }
            S.ThemePreviewCard { objectName: "catalog-theme-automatic"; Layout.fillWidth: true; theme: sample.theme; text: qsTr("Automatic"); caption: qsTr("Day and night"); previewSource: Qt.resolvedUrl("theme-preview-light.svg"); secondaryPreviewSource: Qt.resolvedUrl("theme-preview-dark.svg"); changeEnabled: false; C.ButtonGroup.group: previewGroup }
        }
        NameLabel { visible: sample.section === "Rounded rectangle"; text: "ChoiceCard" }
        RowLayout {
            visible: sample.section === "Rounded rectangle"; Layout.fillWidth: true
            C.ButtonGroup { id: choiceGroup }
            S.ChoiceCard { objectName: "catalog-choice-card"; Layout.fillWidth: true; theme: sample.theme; text: qsTr("Selects them"); description: qsTr("Open by double-clicking instead"); checked: true; C.ButtonGroup.group: choiceGroup }
            S.ChoiceCard { objectName: "catalog-choice-alternative"; Layout.fillWidth: true; theme: sample.theme; text: qsTr("Opens them"); description: qsTr("Select using the selection marker"); C.ButtonGroup.group: choiceGroup }
        }
        NameLabel { visible: sample.section === "Pill"; text: "AudioSliderPill" }
        RowLayout {
            visible: sample.section === "Pill"
            Layout.fillWidth: true; Layout.maximumWidth: 520; spacing: 12
            S.AudioSliderPill {
                id: audioLevel
                objectName: "catalog-audio-slider"
                Layout.fillWidth: true; Layout.minimumWidth: 160
                theme: sample.theme; value: 65
                onMoved: sample.acted("Audio level: " + Math.round(value) + "% · preview only")
            }
            C.Label { Layout.preferredWidth: 42; text: Math.round(audioLevel.value) + "%"; color: sample.theme.textColor; horizontalAlignment: Text.AlignRight }
        }
        ButtonExamples {
            visible: sample.section === "Pill"
            Layout.fillWidth: true
            theme: sample.theme
            onActed: function(message) { sample.acted(message); }
        }
        NameLabel { visible: sample.section === "Pill"; text: "SearchField" }
        S.SearchField { visible:sample.section === "Pill"; Layout.fillWidth:true; theme:sample.theme; placeholderText:qsTr("Search components…") }
        NameLabel { visible: sample.section === "Pill"; text: "GlassPillSwitcher" }
        S.GlassPillSwitcher {
            visible: sample.section === "Pill"
            Layout.fillWidth: true
            theme: sample.theme
            S.GlassPillTab { text: qsTr("Days") }
            S.GlassPillTab { text: qsTr("Months") }
            S.GlassPillTab { text: qsTr("Years") }
        }
        NameLabel { visible: sample.section === "Pill"; text: "ModePill" }
        S.ModePill {
            visible:sample.section === "Pill"
            Layout.fillWidth:true; theme:sample.theme; mode:sample.modeChoice
            onModeSelected:function(value) { sample.modeChoice=value; sample.acted("Selected " + value + " · preview only"); }
        }
        NameLabel { visible: sample.section === "Pill"; text: "ThemeSelector" }
        S.ThemeSelector {
            visible:sample.section === "Pill"
            Layout.fillWidth:true; Layout.minimumWidth:0
            theme:sample.theme; backdropItem:sample.scene
            model:[{name:"Sequoia · Custom"},{name:"Sequoia · Calm"},{name:"Sequoia · Contrast"}]
            onActivated:sample.acted("Selected " + currentText + " · preview only")
        }
        ColumnLayout {
            visible: sample.section === "Rounded rectangle"
            Layout.fillWidth: true; Layout.maximumWidth: 360; spacing: 12
            NameLabel { text: "MenuHighlight" }
            S.MenuHighlight {
                objectName: "catalog-menu-highlight"
                Layout.fillWidth: true
                theme: sample.theme; highlighted: true
                C.Label { anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; verticalAlignment: Text.AlignVCenter; text: qsTr("Highlighted option"); color: sample.theme.textColor }
            }

        }
        NameLabel { visible: sample.section === "Rounded rectangle"; text: "PopupMenu · MenuItem" }
        S.ActionPill {
            id:related
            objectName:"catalog-related-"+sample.material+"-"+sample.colorMode
            visible:sample.section === "Rounded rectangle"
            theme:sample.theme; text:qsTr("Related settings"); icon.name:S.Icons.related
            property QtObject popup:relatedMenu
            onClicked:relatedMenu.visible ? relatedMenu.close() : relatedMenu.open()
            S.PopupMenu {
                id:relatedMenu; objectName:"catalog-menu-"+sample.material+"-"+sample.colorMode
                theme:sample.theme; trigger:related; backdropItem:sample.scene
                S.MenuItem { text:qsTr("Desktop Effects"); onTriggered:sample.acted("Desktop Effects chosen · preview only") }
                S.MenuItem { text:qsTr("Task Switcher"); onTriggered:sample.acted("Task Switcher chosen · preview only") }
                S.MenuItem { text:qsTr("Screen Locking"); onTriggered:sample.acted("Screen Locking chosen · preview only") }
                S.MenuItem { text:qsTr("Login Screen"); onTriggered:sample.acted("Login Screen chosen · preview only") }
            }
        }
        C.Label { visible:sample.section === "Rounded rectangle"; Layout.fillWidth:true; wrapMode:Text.WordWrap; text:qsTr("Click to open. Click again to close. Menus fit their labels and open below when space allows."); color:sample.theme.mutedColor; font.pixelSize:13 }
        NameLabel { visible: sample.section === "Rounded rectangle"; text: "Panel" }
        S.Panel {
            visible:sample.section === "Rounded rectangle"
            Layout.fillWidth:true; implicitHeight:125; theme:sample.theme
            ColumnLayout { anchors.fill:parent; anchors.margins:S.Tokens.panelPadding
                C.Label { text:qsTr("A content island"); color:sample.theme.textColor; font.bold:true }
                C.Label { Layout.fillWidth:true; wrapMode:Text.WordWrap; text:qsTr("12 px padding. An 18 px radius. Shared rim intensity."); color:sample.theme.mutedColor }
                S.ActionPill { text:qsTr("An action inside"); theme:sample.theme; onClicked:sample.acted("Panel action clicked") }
            }
        }
        S.Panel { visible:sample.section === "Rounded rectangle"; Layout.fillWidth:true; implicitHeight:58; theme:sample.theme; accent:true
            C.Label { anchors.centerIn:parent; text:qsTr("Selected / accented panel"); color:sample.theme.textColor }
        }
        NameLabel { visible: sample.section === "Rounded rectangle"; text: "MaterialSurface" }
        S.MaterialSurface {
            id: materialExample
            visible: sample.section === "Rounded rectangle"
            Layout.fillWidth: true; implicitHeight: 110
            theme: sample.theme; backdropItem: sample.scene
            Connections { target: sample.Window.window; function onAfterAnimating() { materialExample.updateOrigin(); } }
            C.Label { anchors.centerIn: parent; text: qsTr("Backdrop, tint and optical rim"); color: sample.theme.textColor }
        }
        NameLabel { visible: sample.section === "Rounded square"; text: "IconTile" }
        GridLayout {
            visible: sample.section === "Rounded square"
            Layout.fillWidth: true; columns: Math.max(1, Math.min(4, Math.floor(width / 170)))
            columnSpacing: 16; rowSpacing: 16; uniformCellWidths: true
            Repeater {
                model: S.Icons.appearance
                ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 6
                    S.IconTile {
                        Layout.alignment: Qt.AlignHCenter
                        // Preserve the actual square dimensions; don't stretch tiles.
                        Layout.preferredWidth: S.Tokens.tileSize; Layout.preferredHeight: S.Tokens.tileSize
                        theme: sample.theme; text: parent.modelData.name; iconName: parent.modelData.icon
                        onClicked: sample.acted(text + " clicked · preview only")
                    }
                    C.Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: parent.modelData.name; color: sample.theme.mutedColor; font.pixelSize: 11 }
                }
            }
        }
        NameLabel { visible: sample.section === "Rounded rectangle"; text: "SettingsGrid · SettingTile" }
        S.SettingsGrid {
            objectName: "settings-grid-" + sample.material + "-" + sample.colorMode
            visible: sample.section === "Rounded rectangle"
            Layout.fillWidth: true
            theme: sample.theme
            backdropItem: sample.scene
            Layout.fillHeight: false
            maximumColumns: 2
            property var catalogModel: [
                {key:"scheme", label:qsTr("Color scheme"), type:"choice", value:sample.colorDraft.scheme, options:kdeColorsSnapshot.schemes, description:qsTr("Installed KDE schemes")},
                {key:"source", label:qsTr("Accent source"), type:"choice", value:sample.colorDraft.source, options:[{name:qsTr("From scheme"),value:"scheme"},{name:qsTr("From wallpaper"),value:"wallpaper"},{name:qsTr("Custom color"),value:"custom"}], description:qsTr("How the accent is chosen")},
                {key:"custom", label:qsTr("Custom accent"), type:"color", value:sample.colorDraft.custom, enabled:sample.colorDraft.source === "custom", description:qsTr("Choose Custom color to edit")},
                {key:"fullColors", label:qsTr("All color settings"), type:"action", actionText:qsTr("Open Colors…"), description:qsTr("Full settings page shortcut")}
            ]
            model: catalogModel
            function restoreCatalogModel() { model = Qt.binding(function() { return catalogModel; }); }
            onSettingEdited: function(key, value) { sample.editColor(key, value); }
            onActionRequested: sample.acted("Open KDE Colors · navigation preview only")
        }
        C.Label {
            visible: sample.section === "Rounded rectangle"
            Layout.fillWidth: true; wrapMode: Text.WordWrap
            text: qsTr("Try a local draft. Your desktop stays unchanged.")
            color: sample.theme.mutedColor; font.pixelSize: 11
        }
        ColumnLayout {
            visible:sample.section === "Rounded square"; Layout.fillWidth:true; spacing:10
            NameLabel { text: "FullIcons" }
            Repeater {
                model:[{name:qsTr("Home"),icon:"go-home"},{name:qsTr("Installed"),icon:"view-list-details"},{name:qsTr("Updates"),icon:"update-none"},{name:qsTr("Settings"),icon:"configure"}]
                C.AbstractButton {
                    id:fullIconSample
                    required property var modelData
                    Layout.fillWidth:true; implicitHeight:46
                    checkable:true; hoverEnabled:true
                    Accessible.name:modelData.name
                    contentItem:RowLayout {
                        spacing:12
                        S.FullIcons { theme:sample.theme; source:fullIconSample.modelData.icon; selected:fullIconSample.checked; hovered:fullIconSample.hovered }
                        C.Label { Layout.fillWidth:true; text:fullIconSample.modelData.name; color:sample.theme.textColor }
                        S.FullIcons { theme:sample.theme; source:fullIconSample.modelData.icon; selected:true }
                        S.FullIcons { theme:sample.theme; source:fullIconSample.modelData.icon; enabled:false }
                    }
                    onClicked:sample.acted("Full Icons · " + modelData.name + (checked ? " selected" : " deselected"))
                }
            }
            C.Label { Layout.fillWidth:true; wrapMode:Text.WordWrap; text:qsTr("Normal / selected / disabled. Hover or click a row to try it."); color:sample.theme.mutedColor; font.pixelSize:11 }
        }
        NameLabel { visible: sample.section === "Freeform"; text: "Icons" }
        C.Label { visible: sample.section === "Freeform"; Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("Glyph assets without a control container. The same assets are used inside the shaped components."); color: sample.theme.mutedColor }
        GridLayout {
            visible: sample.section === "Freeform"; Layout.fillWidth: true
            columns: Math.max(1, Math.min(4, Math.floor(width / 170))); columnSpacing: 16; rowSpacing: 20
            uniformCellWidths: true
            Repeater {
                model: S.Icons.appearance.concat([{name:qsTr("Back"),icon:S.Icons.back},{name:qsTr("Forward"),icon:S.Icons.forward},{name:qsTr("Save"),icon:S.Icons.save},{name:qsTr("Refresh"),icon:S.Icons.refresh},{name:qsTr("Home"),icon:S.Icons.home},{name:qsTr("Close"),icon:S.Icons.close}])
                ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 8
                    K.Icon { Layout.alignment: Qt.AlignHCenter; implicitWidth: 32; implicitHeight: 32; source: parent.modelData.icon; color: sample.theme.textColor }
                    C.Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter; text: parent.modelData.name; color: sample.theme.mutedColor; font.pixelSize: 11 }
                }
            }
        }
        C.Label { Layout.fillWidth:true; text:sample.material === "solid" ? qsTr("Opaque surfaces") : sample.material === "transparent" ? qsTr("Translucent surfaces · solid actions") : qsTr("Glass surfaces · glass actions · optical rims"); color:sample.theme.mutedColor; font.pixelSize:11; wrapMode:Text.WordWrap }
    }
}
