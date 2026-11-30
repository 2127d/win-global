// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid

// Decorate only this applet's ConfigView. Keep Plasma's navigation, page loading,
// shortcuts, plugin settings and unsaved-change handling in charge of behavior.
Item {
    id: frame
    visible: false

    readonly property int inset: 12
    readonly property int gap: 12
    readonly property int contentInset: 12

    Component {
        id: roundedPage
        OpacityMask {
            id: mask
            objectName: "sequoiaStartSettingsPageMask"
            maskSource: Rectangle {
                width: mask.width
                height: mask.height
                radius: 20
                color: "white"
                antialiasing: true
            }
        }
    }

    Component {
        id: surface
        Kirigami.ShadowedRectangle {
            radius: 20
            Kirigami.Theme.colorSet: Kirigami.Theme.Button
            Kirigami.Theme.inherit: false
            color: Kirigami.Theme.backgroundColor
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
            shadow.size: 6
            shadow.yOffset: 2
            shadow.color: Qt.rgba(0, 0, 0, 0.16)
        }
    }

    property Item categoryList: null

    Component {
        id: categoryGlow
        Item {
            id: selection
            objectName: "sequoiaStartSettingsSelection"
            required property QQC2.ItemDelegate control
            readonly property color accentColor: Kirigami.Theme.highlightColor
            readonly property bool selected: control.highlighted

            RadialGradient {
                objectName: "sequoiaStartSettingsSelectionGlow"
                anchors.centerIn: parent
                width: Math.min(86, parent.width - 20)
                height: Math.min(68, parent.height + 4)
                visible: GraphicsInfo.api !== GraphicsInfo.Software
                horizontalRadius: width / 2
                verticalRadius: height / 2
                opacity: selection.selected ? 1 : selection.control.hovered ? 0.18 : 0
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.alpha(selection.accentColor, 0.78) }
                    GradientStop { position: 0.35; color: Qt.alpha(selection.accentColor, 0.55) }
                    GradientStop { position: 0.70; color: Qt.alpha(selection.accentColor, 0.18) }
                    GradientStop { position: 1; color: "transparent" }
                }
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
            }
            // Software rendering cannot draw the radial shader. Keep a compact
            // selection cue instead of losing the selected-page indicator.
            Rectangle {
                anchors.centerIn: parent
                width: Math.min(70, parent.width - 28)
                height: parent.height - 8
                radius: 20
                visible: GraphicsInfo.api === GraphicsInfo.Software && selection.selected
                color: Qt.alpha(selection.accentColor, 0.30)
            }
            Rectangle {
                anchors.centerIn: parent
                width: Math.min(86, parent.width - 20)
                height: parent.height - 4
                radius: 16
                color: "transparent"
                border.width: selection.control.visualFocus ? 1 : 0
                border.color: Qt.alpha(selection.accentColor, 0.75)
            }
        }
    }

    function decorateCategories() {
        if (!categoryList) return;
        for (const button of categoryList.children) {
            if (!(button instanceof QQC2.ItemDelegate)
                    || button.background?.objectName === "sequoiaStartSettingsSelection") continue;
            button.background = categoryGlow.createObject(button, { control: button });
            // A glow has no solid selection fill, so retain normal foregrounds.
            for (const child of button.contentItem.children) {
                if (child instanceof QQC2.Label)
                    child.color = Qt.binding(() => button.Kirigami.Theme.textColor);
                else if (child instanceof Kirigami.Icon)
                    child.selected = false;
            }
        }
    }

    function findCategoryList(item) {
        for (const child of item.children) {
            if (child instanceof QQC2.ItemDelegate) return item;
            const found = findCategoryList(child);
            if (found) return found;
        }
        return null;
    }

    Connections {
        target: frame.categoryList
        function onChildrenChanged() { Qt.callLater(frame.decorateCategories); }
    }

    function decorate() {
        if (Plasmoid.pluginName !== "org.sequoia.startmenu"
                || typeof configDialog === "undefined") {
            return;
        }
        const host = configDialog.contentItem.children.find(child =>
            typeof child.applicationWindow === "function" && "globalConfigModel" in child);
        const app = host?.applicationWindow();
        const sidebar = host?.children.find(child => child instanceof QQC2.ScrollView);
        // The host is private Plasma API. Leave a changed shell intact rather
        // than partially restyling it when its expected structure is absent.
        if (!host || !app || !sidebar || !(app instanceof Kirigami.ApplicationItem)) {
            console.warn("Sequoia Start: unrecognized settings shell; keeping native frame");
            return;
        }

        host.objectName = "sequoiaStartSettings";
        // Paint the outer canvas once, using the same Window palette material
        // as Sequoia's decoration (including its alpha). Paint it as an item
        // so Qt composites premultiplied color correctly over a clear window.
        host.color = Qt.binding(() => host.Kirigami.Theme.backgroundColor);
        configDialog.color = "transparent";
        configDialog.objectName = "sequoiaStartMenuSettings";
        host.Layout.minimumWidth += 2 * (inset + contentInset) + gap;
        host.Layout.minimumHeight += 2 * (inset + contentInset);
        for (const child of host.children) {
            if (child instanceof Kirigami.Separator) {
                child.visible = false;
            }
        }

        categoryList = findCategoryList(sidebar);
        decorateCategories();

        sidebar.objectName = "sequoiaStartSettingsSidebar";
        sidebar.z = 1;
        sidebar.anchors.margins = inset;
        sidebar.padding = 6;
        sidebar.background = surface.createObject(sidebar, {
            objectName: "sequoiaStartSettingsSidebarSurface"
        });

        const card = surface.createObject(host, {
            objectName: "sequoiaStartSettingsContentSurface",
            z: 0
        });
        card.anchors.top = host.top;
        card.anchors.bottom = host.bottom;
        card.anchors.left = sidebar.right;
        card.anchors.right = host.right;
        card.anchors.margins = inset;
        card.anchors.leftMargin = gap;

        app.Kirigami.Theme.inherit = false;
        app.Kirigami.Theme.backgroundColor = Qt.binding(() => card.color);
        app.anchors.left = sidebar.right;
        app.z = 1;
        app.anchors.margins = inset + contentInset;
        app.anchors.leftMargin = gap + contentInset;

        // Clip the page stack as a unit: native KCMs and their toolbars each
        // paint backgrounds. Rounding just the outer card leaves square layers.
        app.pageStack.layer.enabled = Qt.binding(() => app.pageStack.GraphicsInfo.api !== GraphicsInfo.Software);
        app.pageStack.layer.effect = roundedPage;
    }

    Component.onCompleted: Qt.callLater(decorate)
}
