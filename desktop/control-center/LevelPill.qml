// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.workspace.dbus as DBus
import "SequoiaPopup" as Popup
import "VolumeIcon.js" as VolumeIcon

Kirigami.ShadowedRectangle {
    id: pill
    objectName: "sequoiaLevelPill"
    required property QtObject osd
    readonly property string symbol: osd?.icon ?? ""
    readonly property bool speaker: symbol.startsWith("audio-volume-")
    readonly property bool handlesLevel: speaker || symbol.startsWith("microphone-sensitivity-")
        || symbol === "video-display-brightness" || symbol === "input-keyboard-brightness"
    readonly property bool progress: osd?.showingProgress ?? false
    readonly property real level: progress ? Math.max(0, Number(osd.osdValue) || 0) : 0
    readonly property real maximum: Math.max(1, osd?.osdMaxValue || 100)
    readonly property string caption: (progress ? osd?.osdAdditionalText : osd?.osdValue) ?? ""
    readonly property bool dark: Kirigami.Theme.backgroundColor.hslLightness < 0.5
    readonly property color ink: dark ? "#f7faff" : "#111e2c"
    readonly property color accent: level > 100 ? "#fa5057" : dark ? "#369bff" : "#087aff"

    visible: handlesLevel
    anchors.fill: parent
    anchors.margins: 4
    radius: height / 2
    antialiasing: true
    property bool glassActive: false
    color: glassActive ? "transparent" : dark ? "#ac132238" : "#b4f3f9ff"
    shadow.size: 4
    shadow.yOffset: 1
    shadow.color: glassActive ? Qt.rgba(0, 0, 0, 0.15) : "#3600152a"

    // Plasma reuses this window. Check the effect on show, not on each key repeat.
    function refreshGlass() {
        DBus.SessionBus.asyncCall({
            service: "org.kde.KWin", path: "/Effects", iface: "org.kde.kwin.Effects",
            member: "isEffectLoaded", arguments: ["sequoia_liquid_glass_v6"], signature: "(s)"
        }, reply => pill.glassActive = reply.value === true, () => pill.glassActive = false);
    }
    Component.onCompleted: refreshGlass()
    Connections {
        target: pill.osd
        function onVisibleChanged() { if (pill.osd.visible) pill.refreshGlass(); }
    }

    Popup.GlassSurface {
        objectName: "levelGlass"
        visible: pill.glassActive
        anchors.fill: parent
        islandGlass: true
        radius: pill.radius
        shadow.size: 0
    }

    Rectangle {
        visible: !pill.glassActive
        anchors.fill: parent
        radius: pill.radius
        antialiasing: true
        gradient: Gradient {
            GradientStop { position: 0; color: pill.dark ? "#36ffffff" : "#74ffffff" }
            GradientStop { position: 0.38; color: "#06ffffff" }
            GradientStop { position: 0.76; color: "#0610233d" }
            GradientStop { position: 1; color: "#20e2f5ff" }
        }
        border.width: 1
        border.color: pill.dark ? "#52ffffff" : "#afffffff"
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Math.max(17, pill.radius * 0.78)
        anchors.rightMargin: anchors.leftMargin
        spacing: 12
        Kirigami.Icon {
            Layout.preferredWidth: 22
            Layout.preferredHeight: 22
            source: pill.speaker ? VolumeIcon.forVolume(pill.level, !pill.progress)
                : pill.symbol === "video-display-brightness" ? "brightness-high-symbolic" : pill.symbol
            isMask: true
            color: pill.speaker ? VolumeIcon.color(pill.level, !pill.progress, pill.ink) : pill.ink
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5
            PC.Label {
                visible: text.length > 0
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                horizontalAlignment: pill.progress ? Text.AlignLeft : Text.AlignHCenter
                textFormat: Text.PlainText
                text: pill.caption
                font.weight: Font.Medium
                elide: Text.ElideRight
                color: pill.ink
            }
            Rectangle {
                visible: pill.progress
                Layout.fillWidth: true
                implicitHeight: 7
                radius: height / 2
                antialiasing: true
                color: pill.dark ? "#38ffffff" : "#30062645"
                Rectangle {
                    objectName: "levelFill"
                    height: parent.height
                    width: parent.width * Math.min(1, pill.level / pill.maximum)
                    radius: height / 2
                    anchors.left: parent.left
                    color: pill.accent
                    antialiasing: true
                }
            }
        }
        PC.Label {
            visible: pill.progress
            id: percent
            text: pill.level.toLocaleString(Qt.locale(), "f", 0) + "%"
            horizontalAlignment: Text.AlignRight
            Layout.minimumWidth: widest.advanceWidth
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
            color: pill.level > 100 ? (pill.dark ? "#ff9393" : "#b1192b") : pill.ink
            TextMetrics { id: widest; text: "100%"; font: percent.font }
        }
    }
}
