// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import org.kde.kirigami as K
import org.sequoia.components 1.0 as S

ColumnLayout {
    id: root
    required property var settings
    required property S.Theme theme
    readonly property real choiceCardMaximumWidth: 400
    readonly property real settingsMaximumWidth: choiceCardMaximumWidth * 2 + 12
    signal setPreference(string name, var value)
    spacing: 8
    K.Heading { color: root.theme.textColor; text: i18n("Animation speed"); level: 3; Layout.topMargin: 4; Layout.fillWidth: true; Layout.maximumWidth: root.settingsMaximumWidth; Layout.alignment: Qt.AlignHCenter }
    S.SliderPill {
        id: speed; objectName: "homeQuickAnimation"
        Layout.fillWidth: true; Layout.maximumWidth: root.settingsMaximumWidth; Layout.alignment: Qt.AlignHCenter
        theme: root.theme; showTicks: true
        readonly property var valueMapping: [4, 2, 1.5, 1, 0.75, 0.5, 0]
        from: 0; to: 6; stepSize: 1; snapMode: C.Slider.SnapAlways
        value: { const index = valueMapping.findIndex(item => item <= root.settings.animationDurationFactor); return index >= 0 ? index : 6; }
        enabled: !root.settings.isImmutable("animationDurationFactor")
        onMoved: root.setPreference("animationDurationFactor", valueMapping[value])
        Accessible.name: i18n("Animation speed")
    }
    RowLayout {
        Layout.fillWidth: true; Layout.maximumWidth: root.settingsMaximumWidth; Layout.alignment: Qt.AlignHCenter
        C.Label { text: i18n("Slow"); color: root.theme.mutedColor }
        Item { Layout.fillWidth: true }
        C.Label { text: i18n("Instant"); color: root.theme.mutedColor }
    }
    K.Heading { color: root.theme.textColor; text: i18n("Clicking files or folders"); level: 3; Layout.topMargin: 4; Layout.fillWidth: true; Layout.maximumWidth: clickOptions.width; Layout.alignment: Qt.AlignHCenter }
    GridLayout {
        id: clickOptions
        Layout.fillWidth: true; columns: root.width < 580 ? 1 : 2; columnSpacing: 8; rowSpacing: 8
        Layout.maximumWidth: columns * root.choiceCardMaximumWidth + (columns - 1) * columnSpacing
        Layout.alignment: Qt.AlignHCenter
        C.ButtonGroup { id: clickGroup }
        S.ChoiceCard {
            padding: 10; implicitHeight: Math.max(72, implicitContentHeight + 20)
            objectName: "homeQuickDoubleClick"
            Layout.fillWidth: true; Layout.preferredWidth: 260; Layout.maximumWidth: root.choiceCardMaximumWidth; theme: root.theme
            text: i18n("Selects them"); description: i18n("Open by double-clicking instead")
            checked: !root.settings.singleClick; C.ButtonGroup.group: clickGroup
            enabled: !root.settings.isImmutable("singleClick")
            onToggled: root.setPreference("singleClick", false)
        }
        S.ChoiceCard {
            padding: 10; implicitHeight: Math.max(72, implicitContentHeight + 20)
            objectName: "homeQuickSingleClick"
            Layout.fillWidth: true; Layout.preferredWidth: 260; Layout.maximumWidth: root.choiceCardMaximumWidth; theme: root.theme
            text: i18n("Opens them"); description: i18n("Select by clicking on item's selection marker")
            checked: root.settings.singleClick; C.ButtonGroup.group: clickGroup
            enabled: !root.settings.isImmutable("singleClick")
            onToggled: root.setPreference("singleClick", true)
        }
    }
    AppearanceActionPill { objectName: "homeGeneralBehavior"; Layout.alignment: Qt.AlignHCenter; text: i18n("General Behavior"); icon.name: "configure-symbolic"; onClicked: Qt.callLater(navigation.open, "kcm_workspace") }
}
