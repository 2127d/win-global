// SPDX-License-Identifier: MIT
import QtQuick
import "../details" as Details

Details.DetailLevelSlider {
    property int brightnessStep: 5
    wheelStep: brightnessStep
}
