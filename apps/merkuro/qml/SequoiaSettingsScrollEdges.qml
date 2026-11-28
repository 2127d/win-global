// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as C
import org.kde.kirigami as K
import org.sequoia.components as S

Item {
    id: edges
    required property var page
    readonly property Flickable view: page?.flickable ?? null
    parent: view
    width: view?.width ?? 0
    height: view?.height ?? 0
    z: 10
    S.Theme { id: theme }

    // Keep ScrollView's native scrolling, keyboard and thumb connections.
    // This helper is a typed page property, so it never enters the form layout.
    function attachScrollBar() {
        if (page?.contentItem && view)
            page.contentItem.C.ScrollBar.vertical = bar;
    }
    Component.onCompleted: attachScrollBar()
    onViewChanged: Qt.callLater(attachScrollBar)
    Connections {
        target: edges.page
        function onContentItemChanged() { Qt.callLater(edges.attachScrollBar); }
    }
    property SequoiaGlassScrollBar bar: SequoiaGlassScrollBar {
        parent: edges.page?.contentItem ?? null
        z: 20
        x: parent ? (mirrored ? 0 : parent.width - width) : 0
        y: 0
        height: parent?.height ?? 0
        policy: edges.page?.verticalScrollBarPolicy ?? C.ScrollBar.AsNeeded
        interactive: edges.page?.verticalScrollBarInteractive ?? true
    }

    Rectangle {
        objectName: "sequoiaSettingsTopFade"
        anchors.top: parent.top
        width: parent.width
        height: Math.min(28, edges.height / 4)
        opacity: edges.view && !edges.view.atYBeginning && edges.view.contentHeight > edges.view.height ? 1 : 0
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(theme.windowColor, 1) }
            GradientStop { position: 1; color: Qt.alpha(theme.windowColor, 0) }
        }
        Behavior on opacity { NumberAnimation { duration: theme.duration } }
    }
    Rectangle {
        objectName: "sequoiaSettingsBottomFade"
        anchors.bottom: parent.bottom
        width: parent.width
        height: Math.min(28, edges.height / 4)
        opacity: edges.view && !edges.view.atYEnd && edges.view.contentHeight > edges.view.height ? 1 : 0
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(theme.windowColor, 0) }
            GradientStop { position: 1; color: Qt.alpha(theme.windowColor, 1) }
        }
        Behavior on opacity { NumberAnimation { duration: theme.duration } }
    }
}
