/*
    SPDX-FileCopyrightText: 2013 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2022 Niccolò Venerandi <niccolo@venerandi.com>

    SPDX-License-Identifier: GPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import org.kde.plasma.plasmoid

import org.kde.plasma.core as PlasmaCore
import org.kde.ksvg as KSvg
import org.kde.plasma.components as PC3
import org.kde.draganddrop as DragDrop
import org.kde.kirigami as Kirigami
import org.kde.plasma.shell

import "LayoutManager.js" as LayoutManager

ContainmentItem {
    id: root
    width: 640
    height: 48

//BEGIN properties
    Layout.preferredWidth: isHorizontal ? naturalLength : 52
    Layout.preferredHeight: isHorizontal ? 52 : naturalLength
    Layout.fillWidth: !fitContents
    Layout.fillHeight: !fitContents

    readonly property var panelWindow: Window.window
    readonly property string surfaceMode: builtIn.settings.surfaceMode
    readonly property bool fitContents: panelWindow !== null && panelWindow.lengthMode === Panel.FitContent
    readonly property real naturalLength: launcherLength + builtIn.naturalLength + naturalWidgetLength + 8
    readonly property real naturalWidgetLength: Math.max(Plasmoid.userConfiguring ? (isHorizontal ? 200 : 80) : 0,
        (isHorizontal ? currentLayout.implicitWidth : currentLayout.implicitHeight) + currentLayout.toolBoxSize + 12)
    onPanelWindowChanged: Qt.callLater(applySurfaceMode)
    onSurfaceModeChanged: Qt.callLater(applySurfaceMode)
    function applySurfaceMode() {
        if (!panelWindow || panelWindow.lengthMode === undefined || !surfaceMode) return;
        // Apply only a changed preset. Remember it per containment so subsequent
        // edits in Plasma's panel editor survive a shell restart.
        if (Plasmoid.configuration.lastSurfaceMode === surfaceMode) return;
        panelWindow.lengthMode = surfaceMode === "dock" ? Panel.FitContent : Panel.FillAvailable;
        Plasmoid.configuration.lastSurfaceMode = surfaceMode;
    }

    // The leading slot is exclusively for an application launcher. It is outside
    // the reorderable widget model, so ordinary widgets cannot be moved into it.
    property Item launcherApplet: null
    readonly property bool supportsLaunchers: Plasmoid.immutability !== PlasmaCore.Types.SystemImmutable
    function hasLauncher(url) { return builtIn.hasLauncher(url); }
    function addLauncher(url) { if (supportsLaunchers) builtIn.addLauncher(url); }
    property var launcherPicker: null
    readonly property real launcherLength: launcherApplet ? (isHorizontal ? launcherSlot.width : launcherSlot.height) + 4 : 0

    function isApplicationLauncher(applet) {
        const provides = applet.metaData.rawData["X-Plasma-Provides"] || [];
        return provides.indexOf("org.kde.plasma.launchermenu") !== -1;
    }

    function placeLauncher(appletItem) {
        launcherApplet = appletItem;
        appletItem.parent = launcherSlot;
        appletItem.anchors.fill = launcherSlot;
        Plasmoid.configuration.launcherAppletId = appletItem.Plasmoid.id;
    }

    function showLauncherPicker() {
        if (Plasmoid.immutable) return;
        if (launcherApplet) {
            launcherApplet.Plasmoid.contextualActionsAboutToShow();
            launcherApplet.Plasmoid.internalAction("alternatives")?.trigger();
        } else if (launcherPicker) {
            launcherPicker.show();
            launcherPicker.requestActivate();
        } else {
            const component = Qt.createComponent("LauncherAlternatives.qml");
            launcherPicker = component.createObject(root, { "panel": root });
            component.destroy();
        }
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            objectName: "addLauncherAction"
            text: i18nc("@action:inmenu", "Add Launcher…")
            icon.name: "list-add-symbolic"
            visible: !Plasmoid.immutable
            onTriggered: root.showLauncherPicker()
        }
    ]

    Item {
        id: launcherSlot
        objectName: "launcherSlot"
        // Launcher widgets can use this hint without importing the taskbar's
        // settings module. It already includes panel thickness/padding limits.
        readonly property int taskbarIconSize: builtIn.effectiveIconSize
        readonly property real buttonLength: taskbarIconSize + 2 * builtIn.settings.padding
        visible: root.launcherApplet !== null
        x: root.isHorizontal && root.reverse ? root.width - width - 4 : 4
        y: root.isHorizontal ? 0 : 4
        width: root.isHorizontal ? Math.min(root.width, buttonLength) : root.width
        height: root.isHorizontal ? root.height : Math.min(root.height, buttonLength)
    }

    // Reserve the trailing region for ordinary Plasma widgets. The task strip
    // is a direct child of this containment and never enters appletsModel.
    readonly property real widgetLength: Math.min((isHorizontal ? width : height) * 0.75, naturalWidgetLength)
    readonly property real builtInLength: Math.max(0, (isHorizontal ? width : height) - launcherLength - widgetLength - 8)
    TaskStrip {
        id: builtIn
        x: root.isHorizontal && root.reverse ? root.widgetLength : (root.isHorizontal ? root.launcherLength : 0) + 4
        y: root.isHorizontal ? 0 : root.launcherLength + 4
        width: root.isHorizontal ? root.builtInLength : root.width
        height: root.isHorizontal ? root.height : root.builtInLength
        horizontal: root.isHorizontal
        screenGeometry: root.Plasmoid.containment.screenGeometry
        location: root.Plasmoid.location
    }

    property Item toolBox
    property var layoutManager: LayoutManager

    property ConfigOverlay configOverlay

    property bool isHorizontal: Plasmoid.formFactor !== PlasmaCore.Types.Vertical
    property int fixedWidth: 0
    property int fixedHeight: 0
    property bool hasSpacer
    // True when e.g. the task manager is drag and dropping tasks.
    property bool appletRequestsInhibitDnD: false
    property bool reverse: Application.layoutDirection === Qt.RightToLeft

//END properties

//BEGIN functions
    function checkLastSpacer() {
        for (var i = 0; i < appletsModel.count; ++i) {
            const applet = appletsModel.get(i).applet;
            if (!applet || !applet.visible || !applet.Layout || applet.isPlaceholder) {
                continue;
            }
            if ((isHorizontal && applet.Layout.fillWidth) ||
                (!isHorizontal && applet.Layout.fillHeight)) {
                    hasSpacer = true;
                return;
            }
        }
        hasSpacer = false;
    }

    function plasmoidLocationString(): string {
        switch (Plasmoid.location) {
        case PlasmaCore.Types.LeftEdge:
            return "west";
        case PlasmaCore.Types.TopEdge:
            return "north";
        case PlasmaCore.Types.RightEdge:
            return "east";
        case PlasmaCore.Types.BottomEdge:
            return "south";
        }
        return "";
    }

    // This function is called externally by the Plasma scripting language to setup
    // the panel layout
    function reorderApplets(order) {
        LayoutManager.reorderApplets(order);
    }

//END functions

//BEGIN connections
    Containment.onAppletAdded: (applet, geometry) => {
        let pos = Qt.point(geometry.x, geometry.y)
        if ("positionBeforeDeletion" in applet) {
            pos = applet.positionBeforeDeletion
            delete applet.positionBeforeDeletion
        }

        const widgetPos = root.mapToItem(currentLayout, pos.x, pos.y);
        LayoutManager.addApplet(applet, widgetPos.x, widgetPos.y);
        root.checkLastSpacer();

        // When a new preset panel is added, avoid calling save() multiple times
        Qt.callLater(LayoutManager.save);
    }

    Containment.onAppletRemoved: (applet) => {
        let plasmoidItem = root.itemFor(applet);

        if (plasmoidItem && plasmoidItem === root.launcherApplet) {
            root.launcherApplet = null;
            Plasmoid.configuration.launcherAppletId = 0;
        } else if (plasmoidItem) {
            for (let i = 0; i < appletsModel.count; ++i) {
                if (appletsModel.get(i).applet !== plasmoidItem) continue;
                const pos = plasmoidItem.mapToItem(root, 0, 0);
                applet["positionBeforeDeletion"] = pos;
                appletsModel.remove(i);
                break;
            }
        }
        checkLastSpacer();
        LayoutManager.save();
    }

    Plasmoid.onUserConfiguringChanged: {
        if (!Plasmoid.userConfiguring) {
            if (root.configOverlay) {
                if (root.configOverlay.dragAndDropping) {
                    root.configOverlay.finishDragOperation()
                }
                root.configOverlay.destroy();
                root.configOverlay = null;
            }
            return;
        }

        if (Plasmoid.immutable) {
            return;
        }

        Containment.applets.forEach(applet => applet.expanded = false);
        const component = Qt.createComponent("ConfigOverlay.qml");
        configOverlay = component.createObject(this, {
            "anchors.fill": dropArea,
            "anchors.rightMargin": Qt.binding(() => isHorizontal ? toolBox.height : 0),
            "anchors.bottomMargin": Qt.binding(() => !isHorizontal ? toolBox.height : 0),
            "layoutManager": Qt.binding(() => root.layoutManager),
            "appletsModel": appletsModel,
            "currentLayout": currentLayout,
            "appletContainerComponent": appletContainerComponent,
            "dropArea": dropArea,
            "isHorizontal": Qt.binding(() => root.isHorizontal),
            "rootWidth": Qt.binding(() => root.width),
            "reverse": Qt.binding(() => root.reverse),
            "lastSpacer": lastSpacer,
            "addWidgetsButton": addWidgetsButton
        });
        component.destroy();
    }

//END connections

    TapHandler {
        acceptedButtons: Qt.LeftButton
        acceptedDevices: PointerDevice.TouchScreen | PointerDevice.Stylus
        onLongPressed: Plasmoid.internalAction("configure").trigger()
    }

    DragDrop.DropArea {
        id: dropArea
        anchors.fill: parent

        // These are invisible and only used to read panel margins
        // Both will fallback to "standard" panel margins if the theme does not
        // define a normal or a thick margin.
        KSvg.FrameSvgItem {
            id: panelSvg
            visible: false
            imagePath: "widgets/panel-background"
            prefix: [root.plasmoidLocationString(), ""]
        }
        KSvg.FrameSvgItem {
            id: thickPanelSvg
            visible: false
            prefix: ['thick'].concat(panelSvg.prefix)
            imagePath: "widgets/panel-background"
        }
        property bool marginAreasEnabled: panelSvg.margins != thickPanelSvg.margins
        property var marginHighlightSvg: KSvg.Svg{imagePath: "widgets/margins-highlight"}
        //Margins are either the size of the margins in the SVG, unless that prevents the panel from being at least half a smallMedium icon) tall at which point we set the margin to whatever allows it to be that...or if it still won't fit, 1.
        //the size a margin should be to force a panel to be the required size above
        readonly property real spacingAtMinSize: Math.floor(Math.max(1, (root.isHorizontal ? root.height : root.width) - Kirigami.Units.iconSizes.smallMedium)/2)

        Component.onCompleted: {
            LayoutManager.plasmoid = root.Plasmoid;
            LayoutManager.root = root;
            LayoutManager.layout = currentLayout;
            LayoutManager.marginHighlights = [];
            LayoutManager.appletsModel = appletsModel;
            LayoutManager.restore();

            root.Plasmoid.internalAction("configure").visible = Qt.binding(function() {
                return !root.Plasmoid.immutable;
            });
            root.Plasmoid.internalAction("configure").enabled = Qt.binding(function() {
                return !root.Plasmoid.immutable;
            });
        }

        onDragEnter: event => {
            if (Plasmoid.immutable || root.appletRequestsInhibitDnD) {
                event.ignore();
                return;
            }
            //during drag operations we disable panel auto resize
            root.fixedWidth = root.Layout.preferredWidth
            root.fixedHeight = root.Layout.preferredHeight
            appletsModel.insert(LayoutManager.indexAtCoordinates(event.x, event.y), {applet: dndSpacer})
        }

        onDragMove: event => {
            LayoutManager.move(dndSpacer.parent, LayoutManager.indexAtCoordinates(event.x, event.y));
        }

        onDragLeave: event => {
            /*
            * When reordering task items, dragLeave signal will be emitted directly
            * without dragEnter, and in this case parent.index is undefined, so also
            * check if dndSpacer is in appletsModel.
            */
            const spacerContainer = dndSpacer.parent as AppletContainer
            if (typeof(spacerContainer?.index) === "number" && spacerContainer.index > -1) {
                appletsModel.remove(spacerContainer.index);
                root.fixedWidth = root.fixedHeight = 0;
            }
        }

        onDrop: event => {
            appletsModel.remove((dndSpacer.parent as AppletContainer).index);
            const rootPos = dropArea.mapToItem(root, event.x, event.y);
            root.processMimeData(event.mimeData, rootPos.x, rootPos.y);
            event.accept(event.proposedAction);
            root.fixedWidth = root.fixedHeight = 0;
        }

//BEGIN components


        Component {
            id: appletContainerComponent
            // This loader conditionally manages the BusyIndicator, it's not
            // loading the applet. The applet becomes a regular child item.
            AppletContainer {
                id: container

                function getMargins(side, returnAllMargins = false, overrideFillArea = null, overrideThickArea = null): real {
                    if (!applet || !applet.Plasmoid) {
                        return 0;
                    }
                    //Margins are either the size of the margins in the SVG, unless that prevents the panel from being at least half a smallMedium icon + smallSpace) tall at which point we set the margin to whatever allows it to be that...or if it still won't fit, 1.
                    let fillArea = overrideFillArea === null ? applet && (applet.Plasmoid.constraintHints & Plasmoid.CanFillArea) : overrideFillArea
                    let inThickArea = overrideThickArea === null ? container.inThickArea : overrideThickArea
                    var layout = {
                        top: root.isHorizontal, bottom: root.isHorizontal,
                        right: !root.isHorizontal, left: !root.isHorizontal
                    };
                    return ((layout[side] || returnAllMargins) && !fillArea) ? Math.round(Math.min(dropArea.spacingAtMinSize, (inThickArea ? thickPanelSvg.fixedMargins[side] : panelSvg.fixedMargins[side]))) : 0;
                }

                Layout.topMargin: getMargins('top')
                Layout.bottomMargin: getMargins('bottom')
                Layout.leftMargin: getMargins('left')
                Layout.rightMargin: getMargins('right')

                // Always fill width/height, in order to still shrink the applet when there is not enough space.
                // When the applet doesn't want to expand set a Layout.maximumWidth accordingly
                // https://bugs.kde.org/show_bug.cgi?id=473420
                Layout.fillWidth: true
                Layout.fillHeight: true

                onWantsToFillWidthChanged: root.checkLastSpacer()
                onWantsToFillHeightChanged: root.checkLastSpacer()

                availWidth: root.width - Layout.leftMargin - Layout.rightMargin
                availHeight: root.height - Layout.topMargin - Layout.bottomMargin
                function findPositive(first, second) {return first > 0 ? first : second}

    // BEGIN BUG 454095: do not combine these expressions to a function or the bindings won't work
                Layout.minimumWidth: root.isHorizontal ? findPositive(applet?.Layout.minimumWidth, availHeight) : availWidth
                Layout.minimumHeight: !root.isHorizontal ? findPositive(applet?.Layout.minimumHeight, availWidth) : availHeight

                Layout.preferredWidth: root.isHorizontal ? findPositive(applet?.Layout.preferredWidth, Layout.minimumWidth) : availWidth
                Layout.preferredHeight: !root.isHorizontal ? findPositive(applet?.Layout.preferredHeight, Layout.minimumHeight) : availHeight

                Layout.maximumWidth: root.isHorizontal ? (wantsToFillWidth ? findPositive(applet?.Layout.maximumWidth, root.width) : Math.min(applet?.Layout.maximumWidth, Layout.preferredWidth)) : availWidth
                Layout.maximumHeight: !root.isHorizontal ? (wantsToFillHeight ? findPositive(applet?.Layout.maximumHeight, root.height) : Math.min(applet?.Layout.maximumHeight, Layout.preferredHeight)) : availHeight
    // END BUG 454095

                Item {
                    id: marginHighlightElements
                    anchors.fill: parent
                    // index -1 is for floating applets, which do not need a margin highlight
                    opacity: Plasmoid.containment.corona.editMode && dropArea.marginAreasEnabled && !(root.configOverlay?.dragAndDropping ?? false) && container.index != -1 ? 1 : 0
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Kirigami.Units.longDuration
                            easing.type: Easing.InOutQuad
                        }
                    }

                    component SideMargin: KSvg.SvgItem {
                        property string side; property bool fill: true
                        property int inset; property int padding
                        property var west: ({'left': 'top', 'top': 'left', 'right': 'top', 'bottom': 'left'})
                        property var mirror: ({'left': 'right', 'top': 'bottom', 'right': 'left', 'bottom': 'top'})
                        property var onComponentCompleted: {
                            let left = west[side]
                            let right = mirror[left]
                            let up = mirror[side]
                            anchors[up] = undefined
                            if (root.isHorizontal) {
                                height = padding;
                            } else {
                                width = padding;
                            }
                            anchors[left+'Margin'] = - currentLayout.rowSpacing/2 - (container.appletIndex == 0 ? dropArea.anchors[left + 'Margin'] + currentLayout.x : 0)
                            anchors[right+'Margin'] = - currentLayout.rowSpacing/2 - (container.appletIndex == appletsModel.count-1 ? dropArea.anchors[right + 'Margin'] + currentLayout.toolBoxSize : 0)
                            anchors[side+'Margin'] = - inset
                        }
                        elementId: fill ? 'fill' : (root.isHorizontal ? side + (container.inThickArea ? 'left' : 'right') : (container.inThickArea ? 'top' : 'bottom') + side)
                        svg: dropArea.marginHighlightSvg
                        anchors {top: parent?.top; left: parent?.left; right: parent?.right; bottom: parent?.bottom}
                    }
                    Repeater {
                        model: ['top', 'bottom', 'right', 'left']
                        SideMargin {
                            required property string modelData
                            side: modelData
                            inset: container.getMargins(side)
                            visible: (modelData === 'top' || modelData === 'bottom') === root.isHorizontal
                            padding: container.getMargins(side, false, false, container.isMarginSeparator ? false : container.inThickArea)
                        }
                    }
                    Repeater {
                        model: ['top', 'bottom', 'right', 'left']
                        SideMargin {
                            required property string modelData
                            side: modelData
                            inset: -container.getMargins(side, false, false, false)
                            padding: container.getMargins(side, false, false, true) + inset
                            visible: container.isMarginSeparator && (modelData === 'top' || modelData === 'bottom') === root.isHorizontal
                            fill: false
                        }
                    }
                }

                onAppletChanged: {
                    if (applet) {
                        applet.parent = container
                        applet.anchors.fill = container
                    } else {
                        appletsModel.remove(index)
                    }
                }

                active: applet && applet.Plasmoid.busy
                sourceComponent: PC3.BusyIndicator {
                    z: 999
                }

                property int oldX: 0
                property int oldY: 0
                onXChanged: if (oldX) animateFrom(oldX, y)
                onYChanged: if (oldY) animateFrom(x, oldY)
                transform: Translate{id: translation}
                function animateFrom(xa, ya) {
                    if (root.isHorizontal) translation.x = xa - x
                    else translation.y = ya - y
                    oldX = oldY = 0
                    translAnim.running = true
                }
                NumberAnimation {
                    id: translAnim
                    duration: Kirigami.Units.shortDuration
                    easing.type: Easing.OutCubic
                    target: translation
                    properties: "x,y"
                    to: 0
                }
            }
        }
//END components

//BEGIN UI elements

        anchors {
            leftMargin: (root.isHorizontal && !root.reverse ? root.launcherLength + root.builtInLength + 8 : 0) + (root.isHorizontal ? Math.min(dropArea.spacingAtMinSize, panelSvg.fixedMargins.left + currentLayout.rowSpacing) : 0)
            rightMargin: (root.isHorizontal && root.reverse ? root.launcherLength + root.builtInLength + 8 : 0) + (root.isHorizontal ? Math.min(dropArea.spacingAtMinSize, panelSvg.fixedMargins.right + currentLayout.rowSpacing) : 0)
            topMargin: (!root.isHorizontal ? root.launcherLength + root.builtInLength + 8 : 0) + (root.isHorizontal ? 0 : Math.min(dropArea.spacingAtMinSize, panelSvg.fixedMargins.top + currentLayout.rowSpacing))
            bottomMargin: root.isHorizontal ? 0 : Math.min(dropArea.spacingAtMinSize, panelSvg.fixedMargins.bottom + currentLayout.rowSpacing)
        }

        Item {
            id: dndSpacer
            property bool busy: false
            Layout.preferredWidth: width
            Layout.preferredHeight: height
            width: root.isHorizontal ? Kirigami.Units.iconSizes.sizeForLabels * 5 : currentLayout.width
            height: root.isHorizontal ? currentLayout.height : Kirigami.Units.iconSizes.sizeForLabels * 5
        }

        ListModel {
            id: appletsModel
        }

        GridLayout {
            id: currentLayout

            Repeater {
                model: appletsModel
                delegate: appletContainerComponent
            }

            rowSpacing: Kirigami.Units.smallSpacing
            columnSpacing: Kirigami.Units.smallSpacing

            x: 0
            readonly property int toolBoxSize: !root.toolBox || !Plasmoid.containment.corona.editMode ? 0 : (root.isHorizontal ? root.toolBox.width : root.toolBox.height)

            property int horizontalDisplacement: dropArea.anchors.leftMargin + dropArea.anchors.rightMargin + (root.isHorizontal ? currentLayout.toolBoxSize : 0)
            property int verticalDisplacement: dropArea.anchors.topMargin + dropArea.anchors.bottomMargin + (root.isHorizontal ? 0 : currentLayout.toolBoxSize)

    // BEGIN BUG 454095: use lastSpacer to left align applets, as implicitWidth is updated too late
            width: root.width - horizontalDisplacement
            height: root.height - verticalDisplacement

            Item {
                id: lastSpacer
                visible: !root.hasSpacer
                Layout.fillWidth: true
                Layout.fillHeight: true

                /**
                * This index will be used when adding a new panel.
                *
                * @see LayoutManager.indexAtCoordinates
                */
                readonly property alias index: appletsModel.count
            }
    // END BUG 454095

            rows: root.isHorizontal ? 1 : currentLayout.children.length
            columns: root.isHorizontal ? currentLayout.children.length : 1
            flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
            layoutDirection: Application.layoutDirection
        }
    }
    MouseArea {
        anchors.fill: parent
        visible: Containment.corona.editMode && !Plasmoid.userConfiguring
        hoverEnabled: true
        onClicked: Plasmoid.internalAction("configure").trigger()
        Rectangle {
            anchors.fill: parent
            color: Kirigami.Theme.highlightColor
            opacity: 0.5
            visible: parent.containsMouse
        }
        PlasmaCore.ToolTipArea {
            id: toolTipArea
            anchors.fill: parent
            // ContainmentItem may add & markers to the menu for mnemonics
            Kirigami.MnemonicData.label: Plasmoid.internalAction("configure").text
            mainText: Kirigami.MnemonicData.plainTextLabel
            icon: "configure"
        }
        Accessible.name: toolTipArea.mainText
        Accessible.description: i18ndc("plasma_shell_org.kde.plasma.desktop", "@info:whatsthis Accessible description for entering Panel edit mode click area", "Open Panel configuration ui")
        Accessible.role: Accessible.Button
    }
    PC3.ToolButton {
        id: addWidgetsButton
        anchors.centerIn: dropArea
        visible: appletsModel.count === 0 && Plasmoid.userConfiguring
        text: root.isHorizontal ? i18ndc("plasma_shell_org.kde.plasma.desktop", "@action:button opens widget explorer", "Add Widgets…") : undefined
        icon.name: "list-add-symbolic"
        onClicked: Plasmoid.internalAction("add widgets").trigger()
    }
//END UI elements
}
