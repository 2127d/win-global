// SPDX-License-Identifier: MIT
import QtQuick
import "SequoiaPopup" as Popup
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC

ControlGlassSurface {
    id: tile
    required property string title
    required property string subtitle
    required property var symbol
    property bool maskIcon: true
    property bool checkable: true
    property bool selected: false
    property bool available: true
    property bool hasDetails: true
    readonly property bool iconOnly: width < 95
    readonly property bool vertical: !iconOnly && height > width * 0.7
    readonly property bool showArrow: hasDetails && !iconOnly && width >= 150
    readonly property bool compact: width < 180 && !iconOnly && !vertical
    signal triggered()
    signal detailsRequested()
    implicitHeight: Math.max(60, titleMetrics.height + subtitleMetrics.height + 20)
    FontMetrics { id: titleMetrics; font: titleLabel.font }
    FontMetrics { id: subtitleMetrics; font: subtitleLabel.font }
    radius: iconOnly ? Math.min(width, height) / 2 : vertical ? 24 : height / 2
    emphasized: selected
    readonly property color foreground: Kirigami.Theme.textColor

    PC.AbstractButton {
        id: toggle
        property bool held: false
        objectName: tile.title + "Toggle"
        anchors.fill: parent
        enabled: tile.available
        text: tile.title
        Accessible.name: tile.title + ", " + tile.subtitle
        Accessible.role: tile.checkable ? Accessible.CheckBox : Accessible.Button
        Accessible.checkable: tile.checkable
        Accessible.checked: tile.selected
        onPressed: held = false
        onClicked: if (!held) tile.triggered()
        onPressAndHold: { held = true; tile.detailsRequested(); }
        background: Rectangle {
            radius: tile.radius
            color: Qt.alpha(tile.foreground, toggle.hovered ? 0.09 : 0)
            border.width: toggle.activeFocus ? 2 : 0
            border.color: tile.foreground
        }
        contentItem: Item {
            opacity: tile.available ? 1 : 0.5
            Rectangle {
                id: iconDisc
                x: tile.iconOnly || tile.vertical ? (parent.width - width) / 2 : 10
                y: tile.vertical ? 14 : (parent.height - height) / 2
                width: tile.compact ? 24 : 32
                height: width; radius: width / 2
                color: tile.islandGlass ? (tile.selected ? "#fbfdff" : Qt.alpha(tile.foreground, 0.12))
                                        : tile.selected ? Kirigami.Theme.highlightColor : Qt.alpha(tile.foreground, 0.08)
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: 18; height: 18
                    source: tile.symbol
                    color: tile.selected && tile.islandGlass ? Qt.darker(Kirigami.Theme.highlightColor, tile.dark ? 1.4 : 1)
                         : tile.selected ? Kirigami.Theme.highlightedTextColor : tile.foreground
                    isMask: tile.maskIcon
                    selected: tile.selected && !tile.islandGlass
                }
            }
            Column {
                id: titles
                visible: !tile.iconOnly
                x: tile.vertical ? 10 : iconDisc.x + iconDisc.width + 8
                y: tile.vertical ? 54 : (parent.height - implicitHeight) / 2
                width: Math.max(0, parent.width - x - (tile.showArrow ? 38 : 10))
                spacing: 0
                readonly property real availableHeight: tile.height - (tile.vertical ? 62 : 8)
                PC.Label {
                    id: titleLabel
                    width: parent.width
                    text: tile.title
                    font.weight: Font.DemiBold
                    color: tile.foreground
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: titles.availableHeight >= 2 * titleMetrics.height
                                      + (subtitleLabel.visible ? subtitleMetrics.height : 0) ? 2 : 1
                    elide: Text.ElideRight
                }
                PC.Label {
                    id: subtitleLabel
                    objectName: "tileSubtitle:" + tile.title
                    visible: (tile.width >= 150 || tile.vertical) && text.length > 0
                    width: parent.width
                    text: tile.subtitle
                    color: tile.secondaryTextColor
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.9
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: titles.availableHeight >= titleLabel.implicitHeight + 2 * subtitleMetrics.height ? 2 : 1
                    elide: Text.ElideRight
                }
            }
        }
        PC.ToolTip {
            text: tile.title + (tile.subtitle ? ": " + tile.subtitle : "")
            visible: (toggle.hovered || toggle.visualFocus)
                     && (tile.iconOnly || titleLabel.truncated || subtitleLabel.truncated
                         || (!subtitleLabel.visible && tile.subtitle.length > 0))
        }
    }
    Popup.GlassToolButton {
        anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter
        width: 32; height: 32
        padding: 7
        visible: tile.showArrow
        text: qsTr("%1 details").arg(tile.title)
        display: PC.AbstractButton.IconOnly
        contentItem: Kirigami.Icon { source: "go-next-symbolic"; color: tile.foreground; implicitWidth: 16; implicitHeight: 16; isMask: true }
        onClicked: tile.detailsRequested()
        PC.ToolTip { text: parent.text }
    }
}
