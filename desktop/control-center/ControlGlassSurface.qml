// SPDX-License-Identifier: MIT
import QtQuick
import "details" as Details

Details.DetailSurface {
    hovered: hoverHandler.hovered
    HoverHandler { id: hoverHandler }
}
