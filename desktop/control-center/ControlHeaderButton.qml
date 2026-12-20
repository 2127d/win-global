// SPDX-License-Identifier: MIT
import QtQuick
import org.kde.kirigami as Kirigami
import "SequoiaPopup" as Popup
import org.kde.plasma.components as PC

Popup.GlassToolButton {
    id: control
    padding: 4
    topPadding: 2
    bottomPadding: 2
    icon.width: Popup.Tokens.iconSize
    icon.height: Popup.Tokens.iconSize
    contentItem: Kirigami.Icon {
        implicitWidth: control.icon.width
        implicitHeight: control.icon.height
        source: control.icon.name || control.icon.source
        isMask: true
        color: control.enabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
    }
    implicitWidth: display === PC.AbstractButton.IconOnly ? implicitHeight : Math.max(32, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(32, implicitContentHeight + topPadding + bottomPadding)
}
