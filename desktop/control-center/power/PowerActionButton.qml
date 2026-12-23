// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import "../details" as Details

Details.DetailButton {
    id: button
    property bool compact: false
    implicitWidth: Math.max(32, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(compact ? 26 : 32, implicitContentHeight + topPadding + bottomPadding)
    topPadding: compact ? 1 : 7
    bottomPadding: topPadding
    leftPadding: compact ? 8 : 12
    rightPadding: leftPadding
    font: compact ? Kirigami.Theme.smallFont : Kirigami.Theme.defaultFont
    background: Details.DetailSurface {
        radius: Math.min(width, height) / 2
        visible: !button.flat || button.hovered || button.down || button.checked || button.visualFocus
        shadow.size: button.flat ? 0 : 5
        hovered: button.hovered && button.enabled
        pressed: button.down
        emphasized: button.checked
        border.color: {
            if (button.checked) return Qt.alpha(Kirigami.Theme.highlightColor, 0.5)
            if (button.compact && !dark) {
                if (focused) return Kirigami.Theme.highlightColor
                return Qt.rgba(0, 0, 0, hovered || pressed ? 0.26 : 0.18)
            }
            return Qt.rgba(1, 1, 1, dark ? 0.22 : 0.64)
        }
        focused: button.visualFocus
    }
    contentItem: RowLayout {
        spacing: button.compact ? 4 : 6
        Kirigami.Icon {
            visible: !!button.icon.name && button.display !== PC.AbstractButton.TextOnly
            Layout.preferredWidth: button.compact ? 14 : 18
            Layout.preferredHeight: Layout.preferredWidth
            source: button.icon.name
            isMask: true
            color: button.enabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
        }
        PC.Label {
            visible: button.display !== PC.AbstractButton.IconOnly
            Layout.fillWidth: true
            text: button.text
            textFormat: Text.PlainText
            font: button.font
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            color: button.enabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
        }
    }
}
