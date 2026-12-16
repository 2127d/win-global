// SPDX-License-Identifier: MIT
import QtQuick
import "../details" as Details

Details.DetailLevelSlider {
    property int volumeStep: 5
    wheelStep: volumeStep
}
