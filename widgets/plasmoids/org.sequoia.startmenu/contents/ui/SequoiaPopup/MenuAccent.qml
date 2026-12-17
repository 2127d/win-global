// SPDX-License-Identifier: MIT
import QtQuick
import org.kde.kirigami as Kirigami

// Match the native menu's eight-pixel selection and white foreground.
Rectangle {
    property color accentColor: Kirigami.Theme.highlightColor
    radius: Math.min(8, height / 3)
    antialiasing: true

    function linear(channel: real): real {
        return channel <= 0.04045 ? channel / 12.92 : Math.pow((channel + 0.055) / 1.055, 2.4);
    }
    function luminance(c: color): real {
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b);
    }
    color: {
        let c = Qt.alpha(accentColor, 1);
        if (c.hsvSaturation > 0.20 && c.hsvSaturation < 0.80)
            c = Qt.hsva(c.hsvHue, 0.80, c.hsvValue, 1);
        for (let i = 0; i < 20 && 1.05 / (luminance(c) + 0.05) < 4.5; ++i)
            c = Qt.darker(c, 1.06);
        return c;
    }
}
