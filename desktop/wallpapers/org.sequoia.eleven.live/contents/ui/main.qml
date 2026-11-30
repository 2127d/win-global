// SPDX-License-Identifier: MIT
import QtQuick
import org.kde.plasma.plasmoid

WallpaperItem {
    id: wallpaper
    accentColor: "#3478f6"
    BlueHour {
        anchors.fill: parent
        animate: wallpaper.configuration.Animate
        speed: wallpaper.configuration.Speed / 100
        intensity: wallpaper.configuration.Intensity / 100
        showTitle: wallpaper.configuration.ShowTitle
        darkMode: wallpaper.configuration.DarkMode
    }
}
