#!/usr/bin/env python3
"""Build/install a version-checked dashboard for the existing Plasma system tray."""
import argparse
import ctypes.util
import hashlib
import json
import os
import re
from pathlib import Path
import shlex
import shutil
import subprocess
import tempfile
from popup_components import sync
from control_center_details import style_details
from control_center_bluetooth import style_bluetooth
from control_center_audio import style_audio
from control_center_display import style_display
from control_center_displayconfiguration import style_displayconfiguration
from control_center_kdeconnect import style_kdeconnect
from control_center_devices import style_devices
from control_center_printers import style_printers
from control_center_dwell import style_dwell
from control_center_vaults import style_vaults
from control_center_power import style_power
from control_center_clipboard import style_clipboard
from control_center_network import style_network
from control_center_search import style_search_fields
from control_center_menus import style_menu_lifetimes, build_menu_helper, build_qml_helper
from control_center_weather import style_weather
from control_center_contacts import style_contacts
from control_center_dock import style_dock
from control_center_notifications import style_notifications

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'desktop/control-center'
PLUGIN = Path(subprocess.check_output(['qtpaths6', '--query', 'QT_INSTALL_PLUGINS'], text=True).strip()) / 'plasma/applets/org.kde.plasma.systemtray.so'
MEDIA_PLUGIN = PLUGIN.with_name('org.kde.plasma.mediacontroller.so')
MARKER = '.sequoia-control-center'


def replace(text, old, new):
    if text.count(old) != 1:
        raise RuntimeError(f'Plasma tray changed; review the integration anchor: {old!r}')
    return text.replace(old, new, 1)


def normalize_tray_actions(text):
    """Adapt Plasma 6.6/6.7's inline conditions to the newer menu binding.

    A single overflow action must still open a menu, not trigger immediately.
    Preserve newer Plasma's alwaysShowAsMenu condition when already present.
    Every legacy substitution remains checked: unknown layouts still fail closed.
    """
    if re.search(r'\bproperty\s+bool\s+showAsMenu\s*:', text):
        return text
    replacements = (
        ('enabled: visibleActions > 1 ||', 'enabled: showAsMenu ||'),
        ('checked: visibleActions > 1 ?', 'checked: showAsMenu ?'),
        ('checkable: visibleActions > 1 ||', 'checkable: showAsMenu ||'),
        ('contentItem.opacity: visibleActions > 1', 'contentItem.opacity: showAsMenu'),
        ('text: actionsButton.singleAction ? actionsButton.singleAction.text :',
         'text: (actionsButton.singleAction && !showAsMenu) ? actionsButton.singleAction.text :'),
        ('Accessible.role: actionsButton.singleAction ?',
         'Accessible.role: (singleAction && !showAsMenu) ?'),
        ('source: actionsButton.singleAction !== null ?',
         'source: (actionsButton.singleAction && !actionsButton.showAsMenu) ?'),
        ('visible: actionsButton.singleAction\n',
         'visible: actionsButton.singleAction && !actionsButton.showAsMenu\n'),
        ('if (visibleActions > 1) {', 'if (showAsMenu) {'),
        ('if (singleAction) {', 'if (singleAction && !showAsMenu) {'),
        ('property int visibleActions: actions.length',
         'property int visibleActions: actions.length\n'
         '                property bool showAsMenu: visibleActions > 1'),
    )
    for old, new in replacements:
        text = replace(text, old, new)
    return text


def style_expanded_representation(text):
    """Transform the installed tray header; also exercised against KDE fixtures."""
    text = normalize_tray_actions(text)
    text = replace(text, '    id: popup', '''    id: popup
    objectName: "sequoiaControlCenter"
    property bool showAllItems: false
    ControlBackend { id: controls }
    ControlItems {
        id: trayItems
        objectName: "controlCenterItems"
        configuration: Plasmoid.configuration
        sourceModel: Plasmoid.systemTrayModel
    }
    // Only dashboard actions and Back navigate within the popup. Panel
    // activations select their destination directly, even during a quick reopen.
    property bool navigating: false
    function navigateTo(applet, row) {
        navigating = systemTrayState.expanded && dialog.visible;
        try {
            systemTrayState.setActiveApplet(applet, row);
        } finally {
            navigating = false;
        }
    }
    function goHome() {
        navigateTo(null);
        showAllItems = false;
    }
    function openApplet(plugin) {
        const model = Plasmoid.systemTrayModel;
        const role = model.KItemModels.KRoleNames.role("applet");
        for (let row = 0; row < model.rowCount(); ++row) {
            const applet = model.data(model.index(row, 0), role);
            if (applet && applet.Plasmoid.pluginName === plugin) {
                navigateTo(applet, row);
                return;
            }
        }
        goHome();
    }
    Connections {
        target: systemTrayState
        function onActiveAppletChanged() {
            // Switching panel icons can reuse the same detail page index.
            if (!popup.navigating) {
                trayNavigation.finish();
                geometry.reset();
            }
        }
        function onExpandedChanged() {
            if (!systemTrayState.expanded) {
                trayNavigation.finish();
                popup.showAllItems = false;
                dashboard.cancelEdit();
            }
        }
    }''')
    text = replace(text, 'import QtQuick.Layouts', 'import QtQuick.Layouts\nimport QtQuick.Window\nimport org.kde.kitemmodels as KItemModels')
    # Sizes come from the active page, never from the previous popup geometry.
    text = replace(text, '    Layout.minimumWidth: Kirigami.Units.gridUnit * 24', '''    readonly property bool islandMode: dialog.borders === 0
    readonly property bool compactDashboard: !systemTrayState.activeApplet && !showAllItems
    readonly property real dashboardWidth: Math.max(1, Math.min(1600, Math.max(260, Plasmoid.configuration.controlCenterWidth ?? 297), Screen.width - 60))
    readonly property real dashboardHeight: Math.max(1, Math.min(1600, Math.max(240, Plasmoid.configuration.controlCenterHeight ?? 451), Screen.height - 60))
    ControlPopupSizing {
        id: sizing
        page: systemTrayState.activeApplet?.fullRepresentationItem ?? null
        availableWidth: Screen.width - 60
        availableHeight: Screen.height - 100
        headingHeight: plasmoidHeading.height + expandedRepresentation.spacing
            + trayNavigation.Layout.topMargin + trayNavigation.Layout.bottomMargin
    }
    readonly property real targetWidth: compactDashboard ? dashboardWidth : sizing.preferredWidth
    readonly property real targetHeight: compactDashboard ? dashboardHeight : sizing.preferredHeight
    ControlPopupGeometry {
        id: geometry
        objectName: "controlPopupGeometry"
        targetWidth: popup.targetWidth
        targetHeight: popup.targetHeight
        active: systemTrayState.expanded && dialog.visible
        duration: popup.islandMode ? 0 : Kirigami.Units.longDuration
    }
    // A moving minimum/maximum can clamp the main item to the previous
    // page's height while Wayland has already resized its surface.
    Layout.minimumWidth: 1
    Layout.preferredWidth: geometry.appliedWidth
    Layout.maximumWidth: 1600''')
    text = replace(text, '    Layout.minimumHeight: Kirigami.Units.gridUnit * 24', '''    Layout.minimumHeight: 1
    Layout.preferredHeight: geometry.appliedHeight
    Layout.maximumHeight: 1600''')
    text = replace(text, 'visible: systemTrayState.activeApplet && systemTrayState.activeApplet.expanded && (popup.hiddenLayout.itemCount > 0)', 'visible: !!systemTrayState.activeApplet || popup.showAllItems')
    if 'onClicked: systemTrayState.setActiveApplet(null)' in text:
        # Plasma 6.6 has no applet backAction dispatch yet.
        text = replace(text, 'onClicked: systemTrayState.setActiveApplet(null)', 'onClicked: popup.goHome()')
    else:
        text = replace(text, '                    systemTrayState.setActiveApplet(null)\n', '                    popup.goHome()\n')
    text = replace(text, 'i18n("Status and Notifications")', '(popup.showAllItems ? i18n("More tray items") : i18n("Control Center"))')
    # Media and other applets can remove their configure action entirely.
    safe_configure = 'actionsButton.applet?.plasmoid.internalAction("configure")?.text ?? ""'
    if safe_configure not in text:
        legacy_configure = ('actionsButton.applet.plasmoid.internalAction("configure") ? '
                            'actionsButton.applet.plasmoid.internalAction("configure").text : ""')
        old = legacy_configure if legacy_configure in text else 'actionsButton.applet?.plasmoid.internalAction("configure").text ?? ""'
        text = replace(text, old, safe_configure)
    text = replace(text, '        // Grid view of all available items', '''        ControlDashboard {
            id: dashboard
            backend: controls
            layoutJson: Plasmoid.configuration.quickSettingsLayout || ""
            onLayoutCommitted: json => { Plasmoid.configuration.quickSettingsLayout = json; Plasmoid.configuration.writeConfig(); }
            customItems: trayItems.customItems
            otherItems: trayItems.otherItems
            availableCustomItems: trayItems.availableCustomItems
            availableOtherItems: trayItems.availableOtherItems
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: Kirigami.Units.smallSpacing
            visible: !systemTrayState.activeApplet && !popup.showAllItems
            onOpenApplet: plugin => popup.openApplet(plugin)
        }

        // Grid view of all available items''')
    text = replace(text, '            visible: !systemTrayState.activeApplet\n', '            visible: !systemTrayState.activeApplet && popup.showAllItems\n')
    text = replace(text, 'import QtQuick.Window', 'import QtQuick.Window\nimport "../details" as Details')
    text = replace(text, 'height: trayHeading.height + bottomPadding + container.headingHeight',
                   '''height: trayHeading.height + 2 * trayHeading.verticalInset
        topInset: 0
        bottomInset: 0
        leftInset: trayNavigation.Layout.leftMargin
        rightInset: trayNavigation.Layout.rightMargin
        background: Details.DetailSurface { radius: height / 2; elevated: true }''')
    text = replace(text, 'spacing: plasmoidHeading.bottomPadding', 'spacing: 8')
    # The surface and hit targets share a height on every frame of a page change.
    text = replace(text, '''        Behavior on height {
            NumberAnimation { duration: Kirigami.Units.shortDuration / 2; easing.type: Easing.InOutQuad }
        }''', '')
    text = replace(text, '        RowLayout {\n            id: trayHeading', '        ControlHeaderRow {\n            id: trayHeading')
    # Horizontal navigation belongs to the row, including the widget's own switch.
    start = text.index('        ControlHeaderRow {')
    end = text.index('        ControlDashboard {', start)
    header = re.sub(r'^ +KeyNavigation\.(?:left|right): (?:[^\n]*:\n)?[^\n]*\n',
                    '', text[start:end], flags=re.MULTILINE)
    text = text[:start] + header + text[end:]
    text = replace(text, 'icon.name: "application-menu"', 'icon.name: "view-more-symbolic"')
    text = replace(text, '            id: trayHeading', '''            id: trayHeading
            // A taller applet must not stretch the shared header row.
            Layout.fillHeight: false
            Layout.maximumHeight: implicitHeight
            Layout.topMargin: verticalInset
            Layout.leftMargin: plasmoidHeading.leftInset + 6
            Layout.rightMargin: plasmoidHeading.rightInset + 6
            Layout.bottomMargin: verticalInset
            spacing: 6''')
    text = replace(text, '                level: 1', '''                id: headerTitle
                level: 2
                font.weight: Font.DemiBold
                Layout.minimumWidth: 0
                Layout.fillHeight: true
                verticalAlignment: Text.AlignVCenter
                topPadding: 0
                bottomPadding: 0''')
    text = replace(text, 'Layout.topMargin: mergeHeadings ? 0 : dialog.topPadding', 'Layout.topMargin: 0\n            Layout.margins: 4')
    text = replace(text, 'visible: container.appletHasFooter', 'visible: false // Detail pages own their inset footer surfaces.')
    # Retain every native action and key binding, only replace button surfaces.
    text = text.replace('PlasmaComponents.ToolButton {', 'ControlHeaderButton {')
    # Native header actions supply their own icons, bypassing ControlHeaderButton's content.
    for button, indent in [('actionButton', ' ' * 24), ('actionsButton', ' ' * 20)]:
        active = f'active: {button}.hovered'
        text = replace(text, active, f'{active}\n{indent}isMask: true\n{indent}color: Kirigami.Theme.textColor')
    text = text.replace('implicitWidth: Kirigami.Units.iconSizes.smallMedium', 'implicitWidth: 18')
    text = replace(text, '            Repeater {\n                id: primaryActionButtons', '''            Loader {
                id: widgetHeaderControl
                sourceComponent: systemTrayState.activeApplet?.sequoiaHeaderControl ?? null
                visible: !!item
                Layout.alignment: Qt.AlignVCenter
            }

            Repeater {
                id: primaryActionButtons''')
    text = replace(text, 'if (actionsButton.applet === null)',
                   'if (actionsButton.applet === null || actionsButton.applet.sequoiaFooterActions === true)')
    text = replace(text, 'visible: actionsButton.applet && actionsButton.applet.plasmoid.internalAction("configure")',
                   'visible: actionsButton.applet && !actionsButton.applet.sequoiaFooterActions && actionsButton.applet.plasmoid.internalAction("configure")')
    text = replace(text, '                id: primaryActionButtons\n\n                model: {', '''                id: primaryActionButtons

                readonly property int inlineCount: {
                    // Use the popup rail, independent of the layout's minimum width.
                    const gap = trayHeading.spacing;
                    const step = pinButton.implicitWidth + gap;
                    const fixed = step + (backButton.visible ? backButton.implicitWidth + gap : 0)
                        + (configureButton.visible ? configureButton.implicitWidth + gap : 0)
                        + (widgetHeaderControl.visible ? widgetHeaderControl.implicitWidth + gap : 0);
                    const titleSpace = Math.min(headerTitle.implicitWidth, Kirigami.Units.gridUnit * 6);
                    const available = popup.width - trayHeading.Layout.leftMargin - trayHeading.Layout.rightMargin
                        - fixed - titleSpace;
                    const slots = Math.max(0, Math.floor(available / step));
                    if (actionsButton.regularActions.length === 0 && allActions.length <= slots)
                        return allActions.length;
                    return Math.max(0, Math.min(allActions.length, slots - 1));
                }
                readonly property var overflow: allActions.slice(inlineCount)
                model: allActions.slice(0, inlineCount)
                readonly property var allActions: {''')
    text = replace(text, 'return !action.isSeparator && action.priority === PlasmaCore.Action.HighPriority;',
                   'return action.visible && !action.isSeparator && action.priority === PlasmaCore.Action.HighPriority;')
    text = replace(text, 'readonly property var actions: {',
                   'readonly property var actions: primaryActionButtons.overflow.concat(regularActions)\n                readonly property var regularActions: {')
    text = replace(text, 'property bool showAsMenu: visibleActions > 1',
                   'property bool showAsMenu: primaryActionButtons.overflow.length > 0 || visibleActions > 1')
    # Adapt KDE actions to the inset Quick popup. Providers with a QMenu
    # hierarchy still need Plasma's native submenu dispatch.
    text = replace(text, 'visibleActions === 1 && menuItemFactory.object ? menuItemFactory.object.action : null',
                   'visibleActions === 1 ? actions[0] : null')
    text = replace(text, 'checked: showAsMenu ? configMenu.status !== PlasmaExtras.Menu.Closed :',
                   'checked: showAsMenu ? (headerMenu.visible || configMenu.status !== PlasmaExtras.Menu.Closed) :')
    text = replace(text, '                onToggled: {\n                    if (showAsMenu)', '''                readonly property bool hasNativeSubmenus: actions.some(action => !!action.menu)
                Details.DetailActionMenu {
                    id: headerMenu
                    nativeActions: actionsButton.hasNativeSubmenus ? [] : actionsButton.actions
                }
                onAppletChanged: if (headerMenu.visible) headerMenu.close()
                onToggled: {
                    if (showAsMenu)''')
    text = replace(text, '                            configMenu.openRelative();',
                   '                            if (hasNativeSubmenus) configMenu.openRelative();\n                            else headerMenu.openFor(actionsButton);')
    text = replace(text, '                            configMenu.close();',
                   '                            headerMenu.close();\n                            configMenu.close();')
    text = replace(text, '                    model: actionsButton.actions',
                   '                    model: actionsButton.hasNativeSubmenus ? actionsButton.actions : []')
    # Keep dashboard, hidden items and applet views alive in the same popup.
    start = text.index('        ControlDashboard {')
    end = text.index('\n    }\n\n    // Footer', start)
    pages = text[start:end]
    pages = pages.replace('            visible: !systemTrayState.activeApplet && !popup.showAllItems\n', '')
    pages = pages.replace('            visible: !systemTrayState.activeApplet && popup.showAllItems\n', '')
    pages = pages.replace('            visible: systemTrayState.activeApplet\n', '')
    pages = pages.replace('        }\n\n        // Grid view', '        },\n\n        // Grid view')
    pages = pages.replace('        }\n\n        // Container', '        },\n\n        // Container')
    text = text[:start] + '''        ControlNavigation {
            id: trayNavigation
            objectName: "controlNavigation"
            animateChanges: popup.navigating
            stationary: popup.islandMode
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 4
            currentIndex: systemTrayState.activeApplet ? 2 : popup.showAllItems ? 1 : 0
            pages: [
''' + pages + '''
            ]
        }''' + text[end:]
    return text


def build(destination):
    sync(check=True)
    from PySide6.QtCore import QCoreApplication, QDir, QDirIterator, QFile, QPluginLoader, QLibraryInfo
    app = QCoreApplication.instance() or QCoreApplication([])
    # Keep plugin loaders alive while their resources are being copied.
    loaders = []
    def extract(plugin_path, resource, target_dir):
        loader = QPluginLoader(str(plugin_path))
        if not loader.load():
            raise RuntimeError(loader.errorString())
        loaders.append(loader)
        files = QDirIterator(resource, QDir.Files, QDirIterator.Subdirectories)
        while files.hasNext():
            name = files.next()
            source = QFile(name)
            if not source.open(QFile.ReadOnly):
                raise RuntimeError(f'Cannot read {name}')
            target = target_dir / name.removeprefix(resource)
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(bytes(source.readAll()))
        (target_dir / 'qmldir').unlink()
        if not (target_dir / 'main.qml').exists():
            raise RuntimeError(f'No applet entry point: {plugin_path}')
    plugin = QPluginLoader(str(PLUGIN))
    if not plugin.load():
        raise RuntimeError(plugin.errorString())
    tray = destination / 'tray'
    tray.mkdir(parents=True)
    resource = ':/qt/qml/plasma/applet/org/kde/plasma/systemtray/'
    files = QDirIterator(resource, QDir.Files, QDirIterator.Subdirectories)
    while files.hasNext():
        name = files.next()
        source = QFile(name)
        assert source.open(QFile.ReadOnly)
        target = tray / name.removeprefix(resource)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(bytes(source.readAll()))
    # Local sibling QML must not resolve back into the compiled upstream module.
    (tray / 'qmldir').unlink()
    for source in [*SOURCE.glob('*.qml'), *SOURCE.glob('*.js')]:
        if source.name == 'Preview.qml':
            continue
        shutil.copy2(source, tray / source.name)

    shutil.copytree(SOURCE / 'SequoiaPopup', tray / 'SequoiaPopup')
    shutil.copytree(SOURCE / 'NativeLevels', tray / 'NativeLevels')
    build_qml_helper(tray / 'NativeLevels', 'sequoialevels',
                     ['-I/usr/include/KF6/KWindowSystem', '-lKF6WindowSystem'])

    path = tray / 'HiddenItemsView.qml'
    text = replace(path.read_text(), 'import QtQuick\n', 'import QtQuick\nimport "../details" as Details\n')
    path.write_text(replace(text, 'PlasmaComponents3.ScrollView {', 'Details.DetailScrollView {'))

    path = tray / 'main.xml'
    text = replace(path.read_text(), '  </group>', '''    <entry name="quickSettingsLayout" type="String">
      <label>Saved Quick Settings tile order and sizes.</label>
      <default></default>
    </entry>
    <entry name="controlCenterWidth" type="Int">
      <label>Default width of the Control Center content in logical pixels.</label>
      <default>297</default><min>260</min><max>1600</max>
    </entry>
    <entry name="controlCenterHeight" type="Int">
      <label>Default height of the Control Center content in logical pixels.</label>
      <default>451</default><min>240</min><max>1600</max>
    </entry>
  </group>''')
    path.write_text(text)
    path = tray / 'config.qml'
    text = replace(path.read_text(), 'ConfigModel {', '''ConfigModel {
    ConfigCategory {
        name: i18n("Size")
        icon: "transform-scale"
        source: "ConfigSize.qml"
    }''')
    path.write_text(text)

    path = tray / 'ExpandedRepresentation.qml'
    path.write_text(style_expanded_representation(path.read_text()))
    path = tray / 'PlasmoidPopupsContainer.qml'

    text = replace(path.read_text(), 'import QtQuick\n', 'import QtQuick\nimport "../details" as Details\n')
    text = replace(text, 'QQC2.StackView {', 'Details.DetailNavigationStack {')
    # The outer deck owns dashboard/detail navigation. Avoid animating a
    # stale applet into the same space when returning to the detail page.
    text = replace(text, 'const isTransitionEnabled = systemTrayState.expanded;',
                   'const isTransitionEnabled = trayNavigation.animateChanges && dialog.borders !== 0'
                   ' && mainStack.visible && !mainStack.empty && !trayNavigation.busy;')
    text = replace(text, '    focus: true', '''    focus: true
    ControlScrollBars { targetItem: mainStack.currentItem }
    // Also give third-party applets a matching content surface.
    background: Details.DetailSurface {
        objectName: "sequoiaDetailFallback"
        radius: 22
        elevated: true
        visible: mainStack.currentItem !== null
            && mainStack.currentItem.objectName !== "sequoiaDetailPage"
            && mainStack.currentItem.objectName !== "sequoiaWeatherPage"
            && mainStack.currentItem.objectName !== "sequoiaContactsPage"
            && mainStack.activeApplet?.Plasmoid.pluginName !== "org.kde.plasma.mediacontroller"
    }''')
    text = text.replace('activeApplet.fullRepresentationItem.header.background.visible = false',
                        'activeApplet.fullRepresentationItem.header.background.visible = activeApplet.fullRepresentationItem.header.objectName === "sequoiaDetailHeading"')
    text = text.replace('activeApplet.fullRepresentationItem.footer.background.visible = false',
                        'activeApplet.fullRepresentationItem.footer.background.visible = activeApplet.fullRepresentationItem.footer.objectName === "sequoiaDetailHeading"')
    text = replace(text, '    readonly property Item activeApplet: systemTrayState.activeApplet', '''    // Keep the outgoing view until the popup closes or another widget opens.
    property Item previousApplet: null
    readonly property Item activeApplet: systemTrayState.activeApplet ?? (systemTrayState.expanded ? previousApplet : null)''')
    text = replace(text, '    onActiveAppletChanged: {', '''    onActiveAppletChanged: {
        if (systemTrayState.activeApplet) previousApplet = systemTrayState.activeApplet;
        showApplet();
    }
    Connections {
        target: mainStack.activeApplet
        function onFullRepresentationItemChanged() { mainStack.showApplet(); }
    }
    function showApplet() {
        if (activeApplet?.fullRepresentationItem && mainStack.currentItem === activeApplet.fullRepresentationItem) return;''')
    path.write_text(text)
    path = tray / 'main.qml'
    text = replace(path.read_text(), 'visible: root.hiddenLayout.itemCount > 0', 'visible: true // The control center is useful even with no hidden icons.')
    text = replace(text, 'import QtQuick\n', 'import QtQuick\nimport "NativeLevels" as Levels\n')
    text = replace(text, '            appletInterface: root', '''            appletInterface: root

            // AppletPopup stops following preferred sizes after it restores a
            // saved popupWidth/popupHeight. This window serves multiple pages.
            // Keep the applet owner and stable layout limits, and apply the
            // current size explicitly on open and as the page changes.
            function fitPage() {
                if (!visible) return;
                const content = expandedRepresentation.Layout;
                const w = Math.min(maximumWidth, Math.round(content.preferredWidth + leftPadding + rightPadding));
                const h = Math.min(maximumHeight, Math.round(content.preferredHeight + topPadding + bottomPadding));
                if (width !== w) width = w;
                if (height !== h) height = h;
            }
            // Resizing can also change the borders. Recheck padding outside
            // the resize callback to avoid a circular width/height binding.
            onPaddingChanged: Qt.callLater(fitPage)
            Connections {
                target: expandedRepresentation.Layout
                function onPreferredWidthChanged() { dialog.fitPage(); }
                function onPreferredHeightChanged() { dialog.fitPage(); }
            }''')
    text = replace(text, '                    dialog.requestActivate();',
                   '                    dialog.fitPage();\n                    dialog.requestActivate();')
    text = replace(text, 'ContainmentItem {\n    id: root', '''ContainmentItem {
    id: root
    property QtObject sequoiaLevelOsd: Levels.LevelOsd {
        delegate: Component { LevelPill {} }
    }''')
    path.write_text(text)
    # The tooltip for the last hovered panel icon can obscure the next
    # page. Keep tooltips for items inside the expanded overflow grid.
    for name in ('PlasmoidItem.qml', 'StatusNotifierItem.qml'):
        path = tray / name
        text = replace(path.read_text(), '    active: inVisibleLayout || ',
                       '    active: inVisibleLayout ? !systemTrayState.expanded : ')
        path.write_text(text)
    path = tray / 'ExpanderArrow.qml'
    text = path.read_text().replace('i18n("Show hidden icons")', 'i18n("Control Center")').replace('i18n("Show all the items in the system tray in a popup")', 'i18n("Open Control Center")')
    text = replace(text, '    id: tooltip', '    id: tooltip\n    active: !systemTrayState.expanded')
    # Animate the sliders with the native hover and popup state.
    start = text.index('    Kirigami.Icon {')
    text = text[:start] + '''    ControlCenterIcon {
        anchors.centerIn: parent
        width: Math.min(tooltip.iconSize, tooltip.width, tooltip.height)
        height: width
        hovered: tooltip.containsMouse
        expanded: systemTrayState.expanded
    }
}
'''
    path.write_text(text)
    # Round only the artwork in KDE's own expanded media popup. Keep Image as
    # the StackView item so loading, transitions and the blurred backdrop work.
    media_plugin = QPluginLoader(str(MEDIA_PLUGIN))
    if not media_plugin.load():
        raise RuntimeError(media_plugin.errorString())
    media = destination / 'mediacontroller'
    resource = ':/qt/qml/plasma/applet/org/kde/plasma/mediacontroller/'
    files = QDirIterator(resource, QDir.Files, QDirIterator.Subdirectories)
    while files.hasNext():
        name = files.next()
        source = QFile(name)
        assert source.open(QFile.ReadOnly)
        target = media / name.removeprefix(resource)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(bytes(source.readAll()))
    (media / 'qmldir').unlink()
    path = media / 'main.qml'
    text = replace(path.read_text(), 'import plasma.applet.org.kde.plasma.mediacontroller',
                   'import plasma.applet.org.kde.plasma.mediacontroller as NativeMedia')
    text = replace(text, '    GlobalConfig {', '    NativeMedia.GlobalConfig {')
    path.write_text(text)
    path = media / 'AlbumArtStackView.qml'
    text = replace(path.read_text(), 'import QtQuick.Controls',
                   'import QtQuick.Controls\nimport Qt5Compat.GraphicalEffects')
    text = replace(text, '            Image { // Album Art', '''            Image { // Album Art
                id: roundedAlbumArt
                objectName: "sequoiaNativeMediaArtwork"
                layer.enabled: !container.inCompactRepresentation
                    && status === Image.Ready && GraphicsInfo.api !== GraphicsInfo.Software
                layer.effect: OpacityMask {
                    maskSource: Item {
                        width: roundedAlbumArt.width
                        height: roundedAlbumArt.height
                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.min(roundedAlbumArt.paintedWidth, parent.width)
                            height: Math.min(roundedAlbumArt.paintedHeight, parent.height)
                            radius: Math.min(16, width / 2, height / 2)
                            color: "white"
                            antialiasing: true
                        }
                    }
                }''')
    path.write_text(text)
    for source in (SOURCE / 'media').glob('*.qml'):
        shutil.copy2(source, media / source.name)
    dependencies = [PLUGIN, MEDIA_PLUGIN]
    for library in ('Plasma', 'PlasmaQuick'):
        soname = ctypes.util.find_library(library)
        if not soname:
            raise RuntimeError(f'Cannot locate the installed {library} library.')
        dependencies.append(Path(QLibraryInfo.path(QLibraryInfo.LibrariesPath)) / soname)
    dependencies += style_details(destination, SOURCE, PLUGIN.parent, extract, replace)
    style_bluetooth(destination, SOURCE, replace)
    style_audio(destination, SOURCE, replace)
    style_display(destination, SOURCE, replace)
    dependencies += style_displayconfiguration(destination, SOURCE, PLUGIN.parent, extract, replace)
    dependencies += style_kdeconnect(destination, SOURCE, replace)
    style_devices(destination, SOURCE, replace)
    style_printers(destination, SOURCE, replace)
    dependencies += style_vaults(destination, SOURCE, PLUGIN.parent, replace)
    dependencies += style_dwell(destination, SOURCE, PLUGIN.parent, extract, replace)
    style_power(destination, SOURCE, replace)
    style_clipboard(destination, SOURCE, replace)
    style_network(destination, SOURCE, replace)
    dependencies += style_weather(destination, SOURCE, PLUGIN.parent, extract, replace)
    dependencies += style_contacts(destination, SOURCE, PLUGIN.parent, extract, replace)
    dependencies += style_dock(destination, SOURCE, PLUGIN.parent, extract, replace)
    style_notifications(destination, SOURCE, replace)
    style_search_fields(destination)
    build_menu_helper(destination / 'details')
    style_menu_lifetimes(destination)
    (destination / 'manifest.json').write_text(json.dumps({'fingerprints': {
        str(path): hashlib.sha256(path.read_bytes()).hexdigest() for path in dependencies
    }}, indent=2) + '\n')
    (destination / MARKER).write_text('1\n')
    shutil.copy2(SOURCE / 'bridge.cpp', destination / 'bridge.cpp')
    flags = shlex.split(subprocess.check_output(['pkg-config', '--cflags', '--libs', 'Qt6Core'], text=True))
    subprocess.run(['c++', '-std=c++17', '-shared', '-fPIC', str(destination / 'bridge.cpp'), '-o', str(destination / 'tray-qml.so'), *flags, '-ldl'], check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--prefix', type=Path, default=Path(os.environ.get('XDG_DATA_HOME') or Path.home() / '.local/share'))
    parser.add_argument('--stage', action='store_true', help='Build only; do not configure the desktop service')
    parser.add_argument('--remove', action='store_true')
    args = parser.parse_args()
    target = args.prefix.resolve() / 'sequoia-eleven/control-center'
    config = Path(os.environ.get('XDG_CONFIG_HOME') or Path.home() / '.config')
    dropin = config / 'systemd/user/plasma-plasmashell.service.d/50-sequoia-control-center.conf'
    if args.remove:
        if not (target / MARKER).exists():
            raise RuntimeError('No managed Control Center installation found.')
        if dropin.exists():
            if '# Sequoia Eleven Control Center' not in dropin.read_text():
                raise RuntimeError('Service override was modified; review before removing.')
            dropin.unlink()
        shutil.rmtree(target)
        subprocess.run(['systemctl', '--user', 'daemon-reload'], check=True)
        print('Removed Control Center. Restart plasma-plasmashell.service to restore the original tray.')
        return
    if target.exists() and not (target / MARKER).exists():
        raise RuntimeError(f'Refusing to replace an unrelated directory: {target}')
    if not args.stage and dropin.exists() and '# Sequoia Eleven Control Center' not in dropin.read_text():
        raise RuntimeError(f'Refusing to replace an unrelated service override: {dropin}')
    # Build and check every integration anchor before touching the installation.
    with tempfile.TemporaryDirectory(prefix='sequoia-control-center-') as temporary:
        stage = Path(temporary) / 'controlcenter'
        build(stage)
        shutil.copy2(SOURCE / 'launch.py', stage / 'launch.py')
        target.parent.mkdir(parents=True, exist_ok=True)
        if target.exists():
            shutil.rmtree(target)
        shutil.copytree(stage, target)
    if not args.stage:
        dropin.parent.mkdir(parents=True, exist_ok=True)
        launcher = str(target / 'launch.py').replace('%', '%%').replace('"', '\\"')
        dropin.write_text('# Sequoia Eleven Control Center\n[Service]\nExecStart=\n'
                          f'ExecStart=/usr/bin/python3 "{launcher}" /usr/bin/plasmashell --no-respawn\n')
        subprocess.run(['systemctl', '--user', 'daemon-reload'], check=True)
    print(f'Installed Control Center: {target}')
    print('Restart plasma-plasmashell.service to load it. Remove with: python3 tools/install-control-center.py --remove')


if __name__ == '__main__':
    main()
