// SPDX-License-Identifier: GPL-2.0-or-later
pragma Singleton
import QtQml
QtObject {
    readonly property string back: "go-previous"
    readonly property string forward: "go-next"
    readonly property string save: "document-save"
    readonly property string getThemes: "get-hot-new-stuff"
    readonly property string related: "insert-link"
    readonly property string close: "window-close"
    readonly property string search: "edit-find"
    readonly property string refresh: "view-refresh"
    readonly property string home: "go-home"
    readonly property var appearance: [
        {name:qsTr("Global Theme"),icon:"preferences-desktop-theme-global"},
        {name:qsTr("Application Style"),icon:"preferences-desktop-theme-applications"},
        {name:qsTr("Plasma Style"),icon:"preferences-desktop-plasma-theme"},
        {name:qsTr("Colors"),icon:"preferences-desktop-color"},
        {name:qsTr("Window Decorations"),icon:"preferences-desktop-theme-windowdecorations"},
        {name:qsTr("Icons"),icon:"preferences-desktop-icons"},
        {name:qsTr("Pointers"),icon:"preferences-desktop-cursors"},
        {name:qsTr("Fonts"),icon:"preferences-desktop-font"},
        {name:qsTr("Font Management"),icon:"preferences-desktop-font-installer"},
        {name:qsTr("Wallpaper"),icon:"preferences-desktop-wallpaper"},
        {name:qsTr("Animations"),icon:"preferences-desktop-animations"},
        {name:qsTr("System Sounds"),icon:"emblem-music-symbolic"},
        {name:qsTr("Splash Screen"),icon:"preferences-system-splash"},
        {name:qsTr("Taskbar"),icon:"preferences-system-windows"}
    ]
}
