/* SPDX-FileCopyrightText: 2019 Jonah Brüchert <jbb@kaidan.im>
 * SPDX-FileCopyrightText: 2019 Simon Schmeisser <s.schmeisser@gmx.net>
 * SPDX-License-Identifier: GPL-3.0-or-later */
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami
import org.kde.config as KConfig
import org.kde.qrca
import org.sequoia.components as Sequoia

Kirigami.ApplicationWindow {
    id: window
    objectName: "qrcaWindow"
    title: i18n("QRCA")
    width: 980; height: 720
    minimumWidth: 380; minimumHeight: 480
    property Sequoia.Theme theme: Sequoia.Theme {}
    SystemPalette { id: surfacePalette }
    // Use the live app-canvas palette, exactly as the glass decoration does.
    // Explicit preview modes use the same Sequoia material preset alphas.
    readonly property color canvasColor: theme.mode === "system" ? surfacePalette.window
        : Qt.alpha(theme.windowColor, theme.glass ? (theme.dark ? 168 / 255 : 148 / 255) : theme.translucent ? 184 / 255 : 1)
    color: canvasColor.a < 1 ? "transparent" : canvasColor
    // One window surface supplies both the header and the pages; do not stack
    // an opaque style background or a second translucent layer over it.
    background: Rectangle { color: window.canvasColor }
    pageStack.globalToolBar.style: Kirigami.ApplicationHeaderStyle.None
    KConfig.WindowStateSaver { configGroupName: "MainWindow" }

    function passiveNotification(text) { toastLabel.text = text; toast.open(); toastTimer.restart(); }
    Controls.Popup {
        id: toast
        parent: Controls.Overlay.overlay
        x: (parent.width - width) / 2
        y: parent.height - height - 16
        width: Math.min(implicitWidth, parent.width - 32)
        padding: 14
        modal: false; focus: false
        closePolicy: Controls.Popup.NoAutoClose
        contentItem: Controls.Label { id: toastLabel; color: window.theme.textColor; wrapMode: Text.WordWrap }
        background: Sequoia.Panel { theme: window.theme; radius: 20 }
    }
    Timer { id: toastTimer; interval: 2500; onTriggered: toast.close() }
    Component.onCompleted: {
        Qrca.passiveNotificationRequested.connect(passiveNotification);
        if (Qrca.encodeText) createAction.trigger();
        else scanAction.trigger();
    }
    Connections {
        target: Qrca
        function onEncodeTextChanged() {
            if (Qrca.encodeText) createAction.trigger();
            else scanAction.trigger();
        }
    }
    Kirigami.PagePool { id: pages }
    readonly property list<Kirigami.PagePoolAction> navigationActions: [
        Kirigami.PagePoolAction { id: scanAction; text: i18n("Scan"); icon.name: "camera-photo-symbolic"; pagePool: pages; page: "QrCodeScannerPage.qml" },
        Kirigami.PagePoolAction { id: createAction; text: i18n("Create"); icon.name: "document-new-symbolic"; pagePool: pages; page: "QrCodeEncoderPage.qml" },
        Kirigami.PagePoolAction { id: aboutAction; text: i18n("About"); icon.name: "help-about-symbolic"; pagePool: pages; page: "AboutPage.qml" }
    ]
    header: Controls.ToolBar {
        leftPadding: 16; rightPadding: 16; topPadding: 14; bottomPadding: 14
        background: Item {}
        contentItem: RowLayout {
            spacing: 10
            Kirigami.Icon { source: "org.kde.qrca"; Layout.preferredWidth: 32; Layout.preferredHeight: 32 }
            Controls.Label { color: window.theme.textColor; text: "QRCA"; font.bold: true; font.pixelSize: 19; visible: window.width >= 520 }
            Item { Layout.fillWidth: true }
            Repeater {
                model: window.navigationActions
                delegate: Sequoia.ActionPill {
                    required property var modelData
                    theme: window.theme
                    text: modelData.text; icon.name: modelData.icon.name
                    checked: modelData.checked
                    visible: !Qrca.wifiMode || modelData === scanAction
                    objectName: "nav" + modelData.text
                    onClicked: { toast.close(); modelData.trigger(); }
                }
            }
        }
    }
}
