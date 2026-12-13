// SPDX-License-Identifier: MIT
import QtQuick
import "Palettes.js" as Palettes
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
    property bool cfg_DarkMode: false
    property string cfg_ColorPalette: "blue"
    QQC2.Label {
        Kirigami.FormData.isSection: true
        text: qsTr("Blue Hour")
        font.bold: true
    }
    QQC2.Label {
        Kirigami.FormData.isSection: true
        text: qsTr("Breathing color, drifting light and glass lettering. Choose a palette and its light or dark appearance.")
        wrapMode: Text.Wrap
        Layout.maximumWidth: 420
    }
    QQC2.ComboBox {
        id: palette; objectName: "blueHourPalette"
        Kirigami.FormData.label: qsTr("Colors:")
        model: Palettes.choices.map(p => ({ id: p.id, name: qsTranslate("BlueHourPalette", p.name) }))
        textRole: "name"; valueRole: "id"
        currentIndex: Math.max(0, model.findIndex(p => p.id === settings.cfg_ColorPalette))
        onActivated: settings.cfg_ColorPalette = currentValue
    }
    QQC2.ComboBox {
        objectName: "blueHourAppearance"
        Kirigami.FormData.label: qsTr("Appearance:")
        model: [qsTr("Light"), qsTr("Dark")]
        currentIndex: settings.cfg_DarkMode ? 1 : 0
        onActivated: settings.cfg_DarkMode = currentIndex === 1
    }
    Item {
        Kirigami.FormData.isSection: true
        Layout.fillWidth: true; Layout.maximumWidth: 420; Layout.preferredWidth: 420
        Layout.preferredHeight: width * 9 / 16
        BlueHour {
            objectName: "blueHourPalettePreview"
            anchors.fill: parent; animate: false; phase: .047
            paletteId: settings.cfg_ColorPalette; darkMode: settings.cfg_DarkMode
            showTitle: settings.cfg_ShowTitle; intensity: settings.cfg_Intensity / 100
        }
    }
    QQC2.CheckBox { id: animate; text: qsTr("Animate the wallpaper") }
    QQC2.SpinBox { id: speed; Kirigami.FormData.label: qsTr("Motion speed (%):"); from: 25; to: 200; stepSize: 25; enabled: animate.checked }
    QQC2.SpinBox { id: intensity; Kirigami.FormData.label: qsTr("Color intensity (%):"); from: 30; to: 150; stepSize: 10 }
    QQC2.CheckBox { id: title; text: qsTr("Show Sequoia Eleven glass lettering") }
}
