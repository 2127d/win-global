// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
NativeRoundedPreview {
    property Theme theme: Theme {}
    radius: 12
    backgroundColor: theme.buttonColor
    implicitWidth: 240; implicitHeight: implicitWidth / 1.6
}
