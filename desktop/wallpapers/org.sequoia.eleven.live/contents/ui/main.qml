// SPDX-License-Identifier: MIT
import QtQuick
import org.kde.plasma.plasmoid

WallpaperItem {
    id: wallpaper
    accentColor: scene.accentTone
    BlueHour {
        id: scene
        paletteId: wallpaper.configuration.ColorPalette || "blue"
        anchors.fill: parent
        animate: wallpaper.configuration.Animate
        speed: wallpaper.configuration.Speed / 100
        intensity: wallpaper.configuration.Intensity / 100
        showTitle: wallpaper.configuration.ShowTitle
        darkMode: wallpaper.configuration.DarkMode
    }
}
