// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQml.Models
import QtCore
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.taskmanager as TaskManager
import org.kde.kirigami as Kirigami
import org.kde.kwindowsystem as KWindowSystem

PlasmoidItem {
    id: root
    objectName: "sequoiaDesktopMenu"
    preferredRepresentation: fullRepresentation
    implicitWidth: fullRepresentationItem ? fullRepresentationItem.implicitWidth : 260
    implicitHeight: 28
    // Match Global Menu's full panel height, including the panel margins.
    Plasmoid.constraintHints: Plasmoid.CanFillArea
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.status: desktopActive || titleVisible || Plasmoid.userConfiguring
        ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.HiddenStatus
    Plasmoid.onFormFactorChanged: Plasmoid.configuration.formFactor = Plasmoid.formFactor
    Component.onCompleted: Plasmoid.configuration.formFactor = Plasmoid.formFactor
    readonly property Item titleItem: fullRepresentationItem ? fullRepresentationItem.titleItem : null
    readonly property bool titleVisible: titleItem !== null && (titleItem.existsWindowActive
        || (desktopActive && Plasmoid.configuration.showDesktopTitle
            && (titleItem.fallBackText !== "" || Plasmoid.configuration.placeHolderIcon !== "")))

    // An active app without exported menus must still suppress this bar.
    // No screen/desktop filters: an app on another monitor is still active.
    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
    }
    // Track the role notifications as well as row insertion/removal. Binding
    // to QModelIndex.valid alone misses validity changes in some Qt versions.
    property bool applicationActive: false
    function updateFocus() {
        let active = false;
        for (let i = 0; i < windows.count; ++i) {
            const window = windows.objectAt(i);
            if (window && window.activeWindow) { active = true; break; }
        }
        applicationActive = active;
    }
    Instantiator {
        id: windows
        model: tasks
        delegate: QtObject {
            required property var model
            readonly property bool activeWindow: model.IsActive && !model.IsMinimized
            onActiveWindowChanged: Qt.callLater(root.updateFocus)
        }
        onObjectAdded: Qt.callLater(root.updateFocus)
        onObjectRemoved: Qt.callLater(root.updateFocus)
    }
    readonly property bool desktopActive: KWindowSystem.KWindowSystem.showingDesktop || !applicationActive
    onDesktopActiveChanged: if (!desktopActive) popup.close()
    readonly property real menuWidth: (desktopActive || Plasmoid.userConfiguring) && fullRepresentationItem
        ? fullRepresentationItem.menuWidth : 0
    Layout.minimumWidth: menuWidth + (titleVisible ? titleItem.minimumLength : 0)
    Layout.preferredWidth: menuWidth + (titleVisible ? Math.max(0, titleItem.preferredLength) : 0)
    Layout.maximumWidth: menuWidth + (titleVisible ? titleItem.maximumLength : 0)
    Layout.fillWidth: titleVisible && titleItem.inFillLengthMode
    Layout.fillHeight: true
    Plasmoid.onActivated: if (desktopActive) fullRepresentationItem.openMenu(0)

    function run(command) { executable.connectSource(command); }
    function shellQuote(value) { return "'" + value.replace(/'/g, "'\\''") + "'"; }
    function openFolder(location) {
        const url = StandardPaths.writableLocation(location);
        if (url.toString()) Qt.openUrlExternally(url);
    }
    function configureDesktop() {
        const script = "var d = desktopForScreen(" + Plasmoid.containment.screen + "); if (d) d.showConfigurationInterface();";
        run("qdbus-qt6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript " + shellQuote(script));
    }
    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            if (data["exit code"] !== 0) {
                console.warn("Sequoia Desktop Menu:", sourceName, data.stderr);
                root.message = i18n("The action could not be completed. %1", data.stderr || "");
                root.confirmRestart = false;
                messageDialog.visible = true;
            }
        }
    }
    readonly property var menus: [
        {title: i18n("Plasma"), items: [
            {text: i18n("About This System"), command: "kinfocenter"},
            {text: i18n("System Settings…"), command: "systemsettings"},
            {separator: true},
            {text: i18n("Restart Plasma Shell…"), action: "restart"}
        ]},
        {title: i18n("Desktop"), items: [
            {text: i18n("Configure Desktop and Wallpaper…"), action: "configure"},
            {text: i18n("Add Widgets…"), command: "qdbus-qt6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.toggleWidgetExplorer"},
            {text: i18n("Enter Edit Mode"), action: "edit"},
            {separator: true},
            {text: i18n("Display Settings…"), command: "systemsettings kcm_kscreen"}
        ]},
        {title: i18n("Go"), items: [
            {text: i18n("Home"), folder: StandardPaths.HomeLocation},
            {text: i18n("Desktop"), folder: StandardPaths.DesktopLocation},
            {text: i18n("Documents"), folder: StandardPaths.DocumentsLocation},
            {text: i18n("Downloads"), folder: StandardPaths.DownloadLocation},
            {separator: true},
            {text: i18n("Trash"), url: "trash:/"}
        ]},
        {title: i18n("Help"), items: [
            {text: i18n("Plasma Handbook"), url: "help:/plasma-desktop"},
            {text: i18n("Keyboard Shortcuts…"), command: "systemsettings kcm_keys"}
        ]}
    ]
    property int menuIndex: 0
    readonly property bool popupOpen: popup.status === PlasmaExtras.Menu.Open
        || popup.status === PlasmaExtras.Menu.Opening
    function activate(entry) {
        popup.close();
        if (entry.command) run(entry.command);
        else if (entry.url) Qt.openUrlExternally(entry.url);
        else if (entry.folder !== undefined) openFolder(entry.folder);
        else if (entry.action === "configure") configureDesktop();
        else if (entry.action === "edit") Plasmoid.containment.corona.editMode = true;
        else if (entry.action === "restart") {
            confirmRestart = true;
            message = i18n("The desktop and panels will briefly disappear. Your application windows will stay open.");
            messageDialog.visible = true;
            messageDialog.requestActivate();
        }
    }
    fullRepresentation: RowLayout {
        spacing: 0
        property alias titleItem: windowTitle
        readonly property real menuWidth: bar.implicitWidth
        readonly property int count: bar.count
        function openMenu(index) { bar.openMenu(index); }
        WindowTitle {
            id: windowTitle
            screenGeometry: root.screenGeometry
            visible: root.titleVisible
        }
        Row {
        id: bar
        objectName: "desktopMenuBar"
        visible: root.desktopActive || Plasmoid.userConfiguring
        readonly property int count: root.menus.length
        Layout.fillHeight: true
        Layout.preferredWidth: implicitWidth
        function openMenu(index) {
            popup.close();
            root.menuIndex = index;
            popup.visualParent = buttons.itemAt(index);
            popup.openRelative();
        }
        Repeater {
            id: buttons
            model: root.menus
            delegate: PC3.AbstractButton {
                id: button
                required property var modelData
                required property int index
                objectName: "desktopMenuButton-" + index
                text: modelData.title
                font.bold: index === 0
                topPadding: 3
                bottomPadding: topPadding
                leftPadding: Kirigami.Units.smallSpacing * 2 + 2
                rightPadding: leftPadding
                implicitWidth: contentItem.implicitWidth + leftPadding + rightPadding
                height: bar.height
                hoverEnabled: true
                activeFocusOnTab: true
                readonly property bool selected: root.popupOpen && root.menuIndex === index
                onPressed: selected ? popup.close() : bar.openMenu(index)
                onHoveredChanged: if (hovered && root.popupOpen && root.menuIndex !== index) bar.openMenu(index)
                Keys.onLeftPressed: buttons.itemAt((index + bar.count - 1) % bar.count).forceActiveFocus()
                Keys.onRightPressed: buttons.itemAt((index + 1) % bar.count).forceActiveFocus()
                Keys.onDownPressed: bar.openMenu(index)
                Keys.onReturnPressed: bar.openMenu(index)
                Keys.onSpacePressed: bar.openMenu(index)
                contentItem: PC3.Label {
                    text: button.text
                    font: button.font
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: Kirigami.Theme.textColor
                }
                background: Item {
                    Rectangle {
                        objectName: "desktopMenuHighlight"
                        anchors.centerIn: parent
                        width: Math.max(0, parent.width - 2)
                        height: Math.max(0, Math.min(parent.height - 4, button.implicitContentHeight + 8))
                        radius: height / 2
                        antialiasing: true
                        visible: button.selected || (!root.popupOpen && (button.hovered || button.visualFocus))
                        color: Qt.alpha(Kirigami.Theme.textColor, button.selected ? 0.17 : 0.10)
                    }
                }
            }
        }
        }
    }
    // QMenu-backed popups use the same application style, shadows and rounded
    // floating frame as Plasma's global application menu.
    PlasmaExtras.Menu {
        id: popup
        objectName: "desktopMenuPopup"
        visualParent: root.fullRepresentationItem
        transientParent: root.Window.window
        placement: Plasmoid.location === PlasmaCore.Types.BottomEdge
            ? PlasmaExtras.Menu.TopPosedLeftAlignedPopup
            : PlasmaExtras.Menu.BottomPosedLeftAlignedPopup
        preferSeamlessEdges: false
        minimumWidth: 220
    }
    Instantiator {
        model: root.menus[root.menuIndex].items
        delegate: PlasmaExtras.MenuItem {
            required property var modelData
            text: modelData.text || ""
            separator: modelData.separator === true
            onClicked: root.activate(modelData)
        }
        onObjectAdded: (index, object) => popup.addMenuItem(object)
        onObjectRemoved: (index, object) => popup.removeMenuItem(object)
    }
    property bool confirmRestart: false
    property string message: ""
    PlasmaCore.PopupPlasmaWindow {
        id: messageDialog
        objectName: "desktopMenuMessage"
        visible: false
        visualParent: root.fullRepresentationItem
        popupDirection: {
            switch (Plasmoid.location) {
            case PlasmaCore.Types.TopEdge: return Qt.BottomEdge;
            case PlasmaCore.Types.LeftEdge: return Qt.RightEdge;
            case PlasmaCore.Types.RightEdge: return Qt.LeftEdge;
            default: return Qt.TopEdge;
            }
        }
        // Keep an actual gap from the panel, not just the screen edges.
        margin: Kirigami.Units.largeSpacing * 3
        removeBorderStrategy: PlasmaCore.PopupPlasmaWindow.Never
        flags: Qt.Dialog | Qt.FramelessWindowHint
        width: 370 + leftPadding + rightPadding
        height: mainItem.implicitHeight + topPadding + bottomPadding
        hideOnWindowDeactivate: false
        onActiveChanged: if (active) cancelButton.forceActiveFocus()
        mainItem: ColumnLayout {
            PC3.Label {
                Layout.fillWidth: true
                text: root.confirmRestart ? i18n("Restart Plasma Shell?") : i18n("Desktop Menu")
                font.bold: true
            }
            PC3.Label { Layout.fillWidth: true; text: root.message; wrapMode: Text.WordWrap }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                PC3.Button {
                    id: cancelButton
                    text: root.confirmRestart ? i18n("Cancel") : i18n("Close")
                    onClicked: messageDialog.visible = false
                }
                PC3.Button {
                    visible: root.confirmRestart
                    text: i18n("Restart Plasma Shell")
                    onClicked: {
                        messageDialog.visible = false;
                        root.run("systemctl --user --no-block restart plasma-plasmashell.service");
                    }
                }
            }
            Keys.onEscapePressed: messageDialog.visible = false
        }
    }
}
