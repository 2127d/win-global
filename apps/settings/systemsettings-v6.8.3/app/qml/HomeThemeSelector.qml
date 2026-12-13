// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import org.kde.kirigami as K
import org.kde.plasma.landingpage.kcm
import org.sequoia.components 1.0 as S

ColumnLayout {
    id: root
    required property var settings
    required property S.Theme theme
    required property Item backdropItem
    readonly property real themeCardMaximumWidth: 360
    signal selectMode(string packageId, bool automatic)
    signal assignTheme(string setting, string packageId)
    enabled: !settings.isImmutable("lookAndFeelPackage") && !settings.isImmutable("automaticLookAndFeel")
    GridLayout {
        id: themeOptions
        Layout.fillWidth: true; columns: root.width < 440 ? 1 : 3
        Layout.maximumWidth: columns * root.themeCardMaximumWidth + (columns - 1) * columnSpacing
        Layout.alignment: Qt.AlignHCenter
        columnSpacing: 8; rowSpacing: 8
        C.ButtonGroup { id: themeGroup }
        QuickThemeCard {
            id: lightCard; objectName: "homeQuickLight"
            Layout.fillWidth: true; Layout.preferredWidth: 220; Layout.maximumWidth: root.themeCardMaximumWidth
            theme: root.theme; backdropItem: root.backdropItem; text: i18n("Light")
            packageId: root.settings.defaultLightLookAndFeel; variant: LookAndFeel.Variant.Light
            C.ButtonGroup.group: themeGroup
            checked: !root.settings.automaticLookAndFeel && root.settings.lookAndFeelPackage === packageId
            onToggled: root.selectMode(packageId, false)
            onAccepted: packageId => root.assignTheme("defaultLightLookAndFeel", packageId)
        }
        QuickThemeCard {
            id: darkCard; objectName: "homeQuickDark"
            Layout.fillWidth: true; Layout.preferredWidth: 220; Layout.maximumWidth: root.themeCardMaximumWidth
            theme: root.theme; backdropItem: root.backdropItem; text: i18n("Dark")
            packageId: root.settings.defaultDarkLookAndFeel; variant: LookAndFeel.Variant.Dark
            C.ButtonGroup.group: themeGroup
            checked: !root.settings.automaticLookAndFeel && root.settings.lookAndFeelPackage === packageId
            onToggled: root.selectMode(packageId, false)
            onAccepted: packageId => root.assignTheme("defaultDarkLookAndFeel", packageId)
        }
        S.ThemePreviewCard {
            objectName: "homeQuickAutomatic"
            Layout.fillWidth: true; Layout.preferredWidth: 220; Layout.maximumWidth: root.themeCardMaximumWidth
            theme: root.theme; text: i18n("Automatic"); caption: i18n("Day and night"); changeEnabled: false
            previewSource: lightCard.previewSource; secondaryPreviewSource: darkCard.previewSource
            C.ButtonGroup.group: themeGroup
            checked: root.settings.automaticLookAndFeel
            onToggled: root.selectMode("", true)
            C.ToolTip.text: i18n("Use “%1” during the day and “%2” at night", lightCard.caption, darkCard.caption)
            C.ToolTip.visible: hovered; C.ToolTip.delay: K.Units.toolTipDelay
        }
    }
}
