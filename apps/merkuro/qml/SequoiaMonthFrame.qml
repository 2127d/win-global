// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as K
import org.sequoia.components as S

// Cover only the outside of the rounded frame. Unlike a shader mask this also
// works with the software renderer, and leaves the native calendar interactive.
Canvas {
    id: frame
    objectName: "sequoiaMonthFrame"
    property real radius: S.Tokens.panelRadius
    property color surfaceColor: K.Theme.backgroundColor
    property color lineColor: Qt.alpha(K.Theme.textColor, 0.22)
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onRadiusChanged: requestPaint()
    onSurfaceColorChanged: requestPaint()
    onLineColorChanged: requestPaint()
    onAvailableChanged: if (available) requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const r = Math.min(radius, width / 2, height / 2);
        ctx.fillStyle = surfaceColor;
        for (let corner = 0; corner < 4; ++corner) {
            ctx.save();
            ctx.translate(corner === 1 || corner === 2 ? width : 0,
                          corner >= 2 ? height : 0);
            ctx.rotate(corner * Math.PI / 2);
            ctx.beginPath();
            ctx.moveTo(0, 0);
            ctx.lineTo(r, 0);
            ctx.arc(r, r, r, -Math.PI / 2, -Math.PI, true);
            ctx.closePath();
            ctx.fill();
            ctx.restore();
        }
        ctx.beginPath();
        ctx.roundedRect(0.5, 0.5, width - 1, height - 1, r, r);
        ctx.strokeStyle = lineColor;
        ctx.lineWidth = 1;
        ctx.stroke();
    }
}
