// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    id: settings
    // Plasma supplies these when creating the wallpaper configuration page.
    property var configDialog
    property var wallpaperConfiguration
    twinFormLayouts: typeof parentLayout !== "undefined" && parentLayout ? [parentLayout] : []
    property alias formLayout: settings
    property alias cfg_Animate: animate.checked
    property alias cfg_Speed: speed.value
    property alias cfg_Intensity: intensity.value
    property alias cfg_ShowTitle: title.checked
    property alias cfg_DarkMode: dark.checked
    QQC2.Label {
        Kirigami.FormData.isSection: true
        text: qsTr("Blue Hour")
        font.bold: true
    }
    QQC2.Label {
        Kirigami.FormData.isSection: true
        text: qsTr("Breathing blue light, drifting violet edges and glass lettering. Rendered live from shapes and gradients.")
        wrapMode: Text.Wrap
        Layout.maximumWidth: 420
    }
    QQC2.CheckBox { id: dark; text: qsTr("Dark appearance") }
    QQC2.CheckBox { id: animate; text: qsTr("Animate the wallpaper") }
    QQC2.SpinBox { id: speed; Kirigami.FormData.label: qsTr("Motion speed (%):"); from: 25; to: 200; stepSize: 25; enabled: animate.checked }
    QQC2.SpinBox { id: intensity; Kirigami.FormData.label: qsTr("Blue pulse (%):"); from: 30; to: 150; stepSize: 10 }
    QQC2.CheckBox { id: title; text: qsTr("Show Sequoia Eleven glass lettering") }
}
