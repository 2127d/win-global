// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import org.kde.kirigami as K

// Reuse the desktop delegate: Qt owns icons, shortcuts, exclusive actions,
// mnemonics, submenus and keyboard handling.
C.MenuItem {
    id: control
    property Theme fallbackTheme: Theme { K.Theme.inherit: false }
    property Theme theme: menu && menu.theme !== undefined ? menu.theme : fallbackTheme
    K.Theme.inherit: false
    K.Theme.colorSet: K.Theme.Window
    K.Theme.backgroundColor: theme.windowColor
    K.Theme.textColor: enabled ? theme.textColor : theme.mutedColor
    K.Theme.highlightColor: theme.accentColor
    implicitHeight: visible ? Math.max(34, implicitContentHeight + topPadding + bottomPadding,
                                      implicitIndicatorHeight + topPadding + bottomPadding) : 0
}
