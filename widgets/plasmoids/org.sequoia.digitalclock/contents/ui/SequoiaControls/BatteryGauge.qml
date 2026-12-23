// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.coreaddons as Core
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.private.battery

GridLayout {
    id: gauge
    required property var device
    required property bool single
    required property bool pluggedIn
    required property int remainingTime
    required property int chargeStopThreshold
    required property color secondaryColor

    // PluggedIn on a model row means present. AC power is reported separately.
    readonly property bool present: !!device.PluggedIn
    readonly property bool internal: !!device.IsPowerSupply
    readonly property bool charging: device.ChargeState === BatteryControlModel.Charging
    readonly property bool known: Number.isFinite(device.Percent) && device.Percent >= 0
    readonly property real percent: known ? Math.min(100, device.Percent) : 0
    readonly property string name: device.PrettyName || qsTr("Battery")
    readonly property string levelText: known ? qsTr("%1%").arg(percent.toLocaleString(Qt.locale(), "f", 0)) : qsTr("Unknown")
    readonly property color chargeColor: charging || percent > 20 ? (Kirigami.Theme.backgroundColor.hslLightness < 0.5 ? "#38d970" : "#19b958")
        : percent <= 10 ? "#ff453a" : "#ffae16"
    readonly property string symbol: {
        switch (device.Type) {
        case "Mouse": return "input-mouse-symbolic";
        case "Keyboard": return "input-keyboard-symbolic";
        case "Phone": case "Pda": return "smartphone-symbolic";
        case "Ups": return "battery-ups-symbolic";
        case "GamingInput": return "input-gamepad-symbolic";
        case "Headphone": return "audio-headphones-symbolic";
        case "Headset": return "audio-headset-symbolic";
        case "Bluetooth": return "network-bluetooth-symbolic";
        case "Touchpad": return "input-touchpad-symbolic";
        case "Speaker": return "audio-speakers-symbolic";
        case "Tablet": return "tablet-symbolic";
        default: return internal ? "computer-laptop-symbolic" : "battery-symbolic";
        }
    }
    readonly property string status: {
        if (charging) return qsTr("Charging");
        if (device.ChargeState === BatteryControlModel.FullyCharged) return qsTr("Fully charged");
        if (device.ChargeState === BatteryControlModel.Discharging) return qsTr("Discharging");
        return internal ? qsTr("Not charging") : "";
    }
    readonly property string details: {
        if (!internal) return "";
        const lines = [];
        if (charging || device.ChargeState === BatteryControlModel.Discharging) {
            if (remainingTime > 0) {
                const duration = Core.Format.formatDuration(remainingTime, Core.FormatTypes.HideSeconds);
                lines.push(charging ? qsTr("%1 to full").arg(duration) : qsTr("%1 left").arg(duration));
            } else if (!charging) lines.push(qsTr("Estimating…"));
        }
        if (device.Capacity > 0) lines.push(qsTr("%1% health").arg(device.Capacity));
        if (pluggedIn && device.Type === "Battery" && chargeStopThreshold > 0 && chargeStopThreshold < 100)
            lines.push(qsTr("Charge limit %1%").arg(chargeStopThreshold));
        return lines.join(" · ");
    }

    columns: single ? 2 : 1
    columnSpacing: 16
    rowSpacing: 7
    readonly property string warningText: device.Capacity > 0 && device.Capacity < 50
        ? qsTr("Battery health is low. Consider replacing it.") : ""
    Accessible.role: Accessible.StaticText
    Accessible.name: [name, levelText, status, details, warningText].filter(Boolean).join(", ")

    Item {
        id: ring
        Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
        Layout.preferredWidth: gauge.single ? 72 : 64
        Layout.preferredHeight: Layout.preferredWidth
        readonly property real stroke: 6
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: "transparent"
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.15)
            border.width: ring.stroke
            antialiasing: true
        }
        Shape {
            anchors.fill: parent
            visible: gauge.known && gauge.percent > 0
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: ring.stroke
                strokeColor: gauge.chargeColor
                capStyle: ShapePath.RoundCap
                fillColor: "transparent"
                PathAngleArc {
                    centerX: ring.width / 2
                    centerY: ring.height / 2
                    radiusX: (ring.width - ring.stroke) / 2
                    radiusY: radiusX
                    startAngle: -90
                    sweepAngle: 3.6 * gauge.percent
                    Behavior on sweepAngle { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
                }
            }
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: gauge.single ? 34 : 30
            height: width
            isMask: true
            source: gauge.symbol
            color: Kirigami.Theme.textColor
        }
        Rectangle {
            visible: gauge.charging
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: 20; height: width; radius: width / 2
            color: gauge.chargeColor
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "#073917"
                    strokeWidth: -1
                    PathSvg { path: "M 11 3 L 5 11 L 9 11 L 8 17 L 15 8 L 11 8 Z" }
                }
            }
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        spacing: 2
        component Caption: PC.Label {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            horizontalAlignment: gauge.single ? Text.AlignLeft : Text.AlignHCenter
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: gauge.secondaryColor
            font: Kirigami.Theme.smallFont
        }
        Caption {
            text: gauge.name
            maximumLineCount: gauge.single ? 2 : 1
            elide: Text.ElideRight
            font: Kirigami.Theme.defaultFont
            color: Kirigami.Theme.textColor
            PC.ToolTip.visible: truncated && hover.hovered
            PC.ToolTip.text: text
            HoverHandler { id: hover }
        }
        PC.Label {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            horizontalAlignment: gauge.single ? Text.AlignLeft : Text.AlignHCenter
            text: gauge.levelText
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * (gauge.known ? (gauge.single ? 1.55 : 1.25) : 1)
            font.weight: Font.DemiBold
            wrapMode: Text.Wrap
        }
        Caption {
            visible: gauge.single && text.length > 0
            text: [gauge.status, gauge.details].filter(Boolean).join(" · ")
        }
        Caption {
            visible: gauge.single && text.length > 0
            text: gauge.warningText
            color: Kirigami.Theme.negativeTextColor
        }
    }
}
