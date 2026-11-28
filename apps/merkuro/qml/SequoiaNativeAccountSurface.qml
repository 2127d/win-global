// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.sequoia.components as S

S.Panel {
    objectName: "sequoiaNativeAccountSurface"
    radius: 24
    color: Qt.alpha(theme.windowColor, theme.glass ? .48 : theme.translucent ? .76 : 1)
}
