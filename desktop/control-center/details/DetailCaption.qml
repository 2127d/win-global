// SPDX-License-Identifier: MIT
import QtQuick
import org.kde.plasma.components as PC

// A freestanding label needs its own contrast layer when the popup has none.
PC.Label {
    leftPadding: plate.floating ? 12 : 0
    rightPadding: leftPadding
    topPadding: plate.floating ? 6 : 0
    bottomPadding: topPadding
    wrapMode: Text.Wrap
    textFormat: Text.PlainText
    background: DetailSurface {
        id: plate
        visible: floating
        radius: Math.min(height / 2, 18)
    }
}
