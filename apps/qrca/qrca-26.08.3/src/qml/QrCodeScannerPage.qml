/*
 *  SPDX-FileCopyrightText: 2020 Nicolas Fella <nicolas.fella@gmx.de>
 *  SPDX-FileCopyrightText: 2016-2019 Kaidan developers and contributors (see the LICENSE file of Kaidan for a full list of copyright authors)
 *  SPDX-FileCopyrightText: 2025 Kai Uwe Broulik <kde@broulik.de>
 *  SPDX-FileCopyrightText: 2025 Salvo 'LtWorf' Tomaselli <ltworf@debian.org>
 *
 *  SPDX-License-Identifier: GPL-3.0-or-later
 */

import QtCore
import QtQml // for Connections.enabled
import QtQuick
import QtQuick.Effects
import org.sequoia.components as Sequoia
import QtQuick.Controls 2.3 as Controls
import QtMultimedia
import org.kde.kirigami as Kirigami
import QtQuick.Layouts 1.3
import org.kde.prison.scanner 1.0 as Prison
import QtQuick.Dialogs
import org.kde.qrca 1.0

Kirigami.Page {
    id: scanner
    objectName: "scanPage"
    padding: 24
    globalToolBarStyle: Kirigami.ApplicationHeaderStyle.None
    background: Item {}
    property Sequoia.Theme theme: applicationWindow().theme
    property bool cameraRequested: false
    function startCamera() {
        if (permission.status === Qt.PermissionStatus.Denied) {
            applicationWindow().passiveNotification(i18n("Allow camera access in system settings, or open an image."));
            return;
        }
        cameraRequested = true;
        if (permission.status === Qt.PermissionStatus.Undetermined) permission.request();
    }
    function openImage(path) {
        selectedImage.source = path;
        const result = Qrca.scanImage(path);
        if (!result.hasContent) {
            applicationWindow().passiveNotification(i18n("No QR code found in the image."));
            return false;
        }
        const content = Qrca.resultContent(result);
        if (Qrca.wifiMode && content.contentType !== QrCodeContent.WifiSetting) {
            applicationWindow().passiveNotification(i18n("This QR code does not contain Wi-Fi settings."));
            return false;
        }
        resultSheet.tag = content;
        resultSheet.open();
        return true;
    }
    title: Qrca.wifiMode ? i18n("Scan a Wi-Fi Code") : i18n("Scan a QR Code")
    CameraPermission { id: permission }

    MediaDevices {
        id: devices
    }

    function asLink(text) {
        return "<a href='" + text + "'>" + text + "</a>";
    }

    Sequoia.SurfaceDialog {
        theme: scanner.theme
        width: Math.min(440, parent ? parent.width - 32 : 440)
        backdropItem: scanner.contentItem
        id: resultSheet
        objectName: "scanResult"

        property var tag
        onTagChanged: resultErrorMessage.visible = false

        header: Kirigami.Heading { color: scanner.theme.textColor;
            padding: 20
            text: {
                switch (resultSheet.tag?.contentType) {
                case QrCodeContent.Text:
                    return i18n("Text found");
                case QrCodeContent.Url:
                    return i18n("URL found");
                case QrCodeContent.VCard:
                    return i18n("Contact found");
                case QrCodeContent.OtpToken:
                    return i18n("OTP URI found");
                case QrCodeContent.Binary:
                    return i18n("Binary data found");
                case QrCodeContent.HealthCertificate:
                    return i18n("Health certificate found");
                case QrCodeContent.TransportTicket:
                    return i18n("Transport ticket found");
                case QrCodeContent.ISBN:
                    return i18n("ISBN found");
                case QrCodeContent.EAN:
                    return i18n("International Article Number found");
                case QrCodeContent.WifiSetting:
                    return i18n("Wi-Fi settings found");
                default:
                    return "";
                }
            }
        }

        contentItem: ColumnLayout {
            implicitWidth: 360
            spacing: 12

            Kirigami.InlineMessage {
                id: resultErrorMessage
                Layout.fillWidth: true
                type: Kirigami.MessageType.Error
                visible: false
            }

            Controls.Label {
                color: scanner.theme.textColor
                Layout.maximumWidth: Kirigami.Units.gridUnit * 20
                Layout.fillWidth: true
                text: {
                    switch (resultSheet.tag?.contentType) {
                    case QrCodeContent.VCard:
                        return Qrca.getVCardName(resultSheet.tag.text);
                    case QrCodeContent.WifiSetting:
                        return Qrca.wifiName(resultSheet.tag.text);
                    default:
                        return resultSheet.tag?.isPlainText ? resultSheet.tag.text : i18n("<binary data>");
                    }
                }
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
            }
        }

        Connections {
            target: Qrca
            enabled: resultSheet.opened && resultSheet.tag?.contentType === QrCodeContent.WifiSetting
            function onWifiConnected(): void {
                if (Qrca.wifiMode) {
                    Qt.quit();
                } else {
                    resultSheet.close();
                }
            }
            function onWifiConnectionFailed(msg): void {
                resultErrorMessage.text = msg;
                resultErrorMessage.visible = true;
            }
        }

        footer: Flow {
            padding: 16
            spacing: 10
            Sequoia.ActionPill { theme: scanner.theme; text: i18n("Done"); onClicked: resultSheet.close() }
            RowLayout {
                spacing: 0
                visible: wifiBusyIndicator.running

                Controls.BusyIndicator {
                    id: wifiBusyIndicator
                    running: resultSheet.tag?.contentType === QrCodeContent.WifiSetting && Qrca.connectingToWifi
                }

                Controls.Label {

                    text: i18nc("Connecting to Wi-Fi", "Connecting…")
                }
            }

            Sequoia.ActionPill {
                theme: scanner.theme
                text: {
                    switch (resultSheet.tag?.contentType) {
                    case QrCodeContent.Url:
                        return i18n("Open");
                    case QrCodeContent.VCard:
                        return i18n("Save Contact");
                    case QrCodeContent.OtpToken:
                        return i18n("Open OTP client");
                    case QrCodeContent.EAN:
                        return i18n("Open Food Facts");
                    case QrCodeContent.ISBN:
                        return i18n("Wikipedia Book Sources");
                    case QrCodeContent.TransportTicket:
                        return i18n("Open KDE Itinerary");
                    case QrCodeContent.HealthCertificate:
                        return i18n("Open in Vakzination");
                    case QrCodeContent.WifiSetting:
                        return i18n("Connect");
                    default:
                        return "";
                    }
                }
                onClicked: {
                    resultErrorMessage.visible = false;

                    switch (resultSheet.tag.contentType) {
                    case QrCodeContent.Url:
                        Qt.openUrlExternally(resultSheet.tag.text);
                        break;
                    case QrCodeContent.VCard:
                        Qrca.saveVCard(resultSheet.tag.text);
                        break;
                    case QrCodeContent.OtpToken:
                        Qt.openUrlExternally(resultSheet.tag.text);
                        break;
                    case QrCodeContent.EAN:
                        Qt.openUrlExternally("https://world.openfoodfacts.org/product/" + resultSheet.tag.text);
                        break;
                    case QrCodeContent.ISBN:
                        Qt.openUrlExternally("https://en.wikipedia.org/wiki/Special:BookSources?isbn=" + resultSheet.tag.text);
                        break;
                    case QrCodeContent.TransportTicket:
                        Qrca.openInApplication(resultSheet.tag, "org.kde.itinerary");
                        break;
                    case QrCodeContent.HealthCertificate:
                        Qrca.openInApplication(resultSheet.tag, "org.kde.vakzination");
                        break;
                    case QrCodeContent.WifiSetting:
                        Qrca.connectToWifi(resultSheet.tag.text);
                        return; // Wait for connection to be established before closing.
                    }
                    resultSheet.close();
                }
                visible: {
                    switch (resultSheet.tag?.contentType) {
                    case QrCodeContent.Binary:
                    case QrCodeContent.Text:
                        return false;
                    case QrCodeContent.TransportTicket:
                        return Qrca.hasApplication("org.kde.itinerary");
                    case QrCodeContent.HealthCertificate:
                        return Qrca.hasApplication("org.kde.vakzination");
                    case QrCodeContent.WifiSetting:
                        return Qrca.canConnectToWifi() && !Qrca.connectingToWifi;
                    }
                    return true;
                }
                icon.name: {
                    switch (resultSheet.tag?.contentType) {
                    case QrCodeContent.VCard:
                        return "document-save";
                    case QrCodeContent.OtpToken:
                        return "document-encrypt";
                    case QrCodeContent.TransportTicket:
                        return Qrca.applicationIconName("org.kde.itinerary");
                    case QrCodeContent.HealthCertificate:
                        return Qrca.applicationIconName("org.kde.vakzination");
                    case QrCodeContent.WifiSetting:
                        return "network-wireless";
                    }
                    return "internet-services";
                }

                Layout.fillWidth: false
            }
            Sequoia.ActionPill {
                theme: scanner.theme
                text: i18n("Copy")
                icon.name: "edit-copy-symbolic"
                onClicked: {
                    Qrca.copyToClipboard(resultSheet.tag);
                    resultSheet.close();
                }
                Layout.fillWidth: true
            }
        }
    }

    Sequoia.SurfaceDialog {
        theme: scanner.theme
        width: Math.min(440, parent ? parent.width - 32 : 440)
        backdropItem: scanner.contentItem
        id: cameraSelectorSheet

        header: Kirigami.Heading { color: scanner.theme.textColor;
            padding: 20
            text: i18n("Select Camera")
        }

        footer: Sequoia.ActionPill { theme: scanner.theme; text: i18n("Done"); onClicked: cameraSelectorSheet.close() }
        contentItem: ListView {
            model: devices.videoInputs
            implicitHeight: Math.min(contentHeight, 320)
            implicitWidth: Kirigami.Units.gridUnit * 20

            delegate: Sequoia.NavigationItem {
                theme: scanner.theme
                text: modelData.description
                width: ListView.view.width
                onClicked: {
                    camera.cameraDevice = modelData;
                    scanner.cameraRequested = true;
                    cameraSelectorSheet.close();
                    scanner_settings.camera_id = modelData.id
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 18
        ColumnLayout {
            Layout.fillWidth: true; Layout.maximumWidth: 960; Layout.alignment: Qt.AlignHCenter
            spacing: 6
            Kirigami.Heading { color: scanner.theme.textColor; text: scanner.title; level: 1 }
            Controls.Label {
 text: i18n("Use your camera or choose an image to read a code."); color: scanner.theme.mutedColor; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        }
        Sequoia.Panel {
            id: scanSurface
            theme: scanner.theme
            Layout.fillWidth: true; Layout.fillHeight: true
            Layout.maximumWidth: 960; Layout.alignment: Qt.AlignHCenter
            Layout.minimumHeight: 180
            Item {
                id: videoFrame
                anchors.fill: parent; anchors.margins: 12
                layer.enabled: true
                layer.effect: MultiEffect { maskEnabled: true; maskSource: frameMask }
                Rectangle { id: frameMask; anchors.fill: parent; radius: 16; color: "white"; layer.enabled: true; visible: false }
                VideoOutput {
                    id: viewfinder
                    anchors.fill: parent
                    visible: camera.active && !selectedImage.visible
                    fillMode: VideoOutput.PreserveAspectCrop
                }
                Image {
                    id: selectedImage
                    anchors.fill: parent; anchors.margins: 8
                    fillMode: Image.PreserveAspectFit
                    visible: source.toString().length > 0
                }
                ColumnLayout {
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 32, 380)
                    spacing: 14
                    visible: !camera.active && !selectedImage.visible
                    Kirigami.Icon { source: "camera-photo-symbolic"; Layout.preferredWidth: 64; Layout.preferredHeight: 64; Layout.alignment: Qt.AlignHCenter; color: scanner.theme.accentColor }
                    Kirigami.Heading { color: scanner.theme.textColor; text: devices.videoInputs.length ? i18n("Ready when you are") : i18n("Scan from an image"); level: 2; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter }
                    Controls.Label {

                        text: camera.error !== Camera.NoError ? camera.errorString : devices.videoInputs.length ? i18n("Start the camera and place a QR code in view.") : i18n("No camera is available. You can still open a QR image.")
                        Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter; color: scanner.theme.mutedColor
                    }
                }
            }
        }
        Flow {
            Layout.fillWidth: true; Layout.maximumWidth: 960; Layout.alignment: Qt.AlignHCenter
            spacing: 10
            Sequoia.ActionPill { theme: scanner.theme; objectName: "openImage"; text: i18n("Open image…"); icon.name: "document-open"; onClicked: openFileDialog.open() }
            Sequoia.ActionPill { theme: scanner.theme; text: scanner.cameraRequested ? i18n("Stop camera") : i18n("Start camera"); icon.name: "camera-photo-symbolic"; visible: devices.videoInputs.length > 0; onClicked: { selectedImage.source = ""; if (scanner.cameraRequested) scanner.cameraRequested = false; else scanner.startCamera(); } }
            Sequoia.ActionPill { theme: scanner.theme; text: i18n("Select camera…"); icon.name: "camera-video-symbolic"; visible: devices.videoInputs.length > 1; onClicked: cameraSelectorSheet.open() }
            Sequoia.ActionPill { theme: scanner.theme; text: i18n("Light"); icon.name: "flashlight-on"; checkable: true; checked: camera.torchMode === Camera.TorchOn; visible: camera.active && camera.isTorchModeSupported(Camera.TorchOn); onClicked: camera.torchMode = checked ? Camera.TorchOn : Camera.TorchOff }
            Sequoia.ActionPill { theme: scanner.theme; text: i18n("Clear image"); icon.name: "edit-clear"; visible: selectedImage.visible; onClicked: selectedImage.source = "" }
        }
    }

    Prison.VideoScanner {
        id: scannerFilter

        onResultContentChanged: result => {
            if (!result.hasContent) {
                return;
            }

            const resultContent = Qrca.resultContent(result);
            if (Qrca.wifiMode && resultContent.contentType !== QrCodeContent.WifiSetting) {
                return;
            }

            resultSheet.tag = resultContent;
            if (!resultSheet.visible) {
                resultSheet.open();
            }
        }
        videoSink: viewfinder.videoSink
    }

    CaptureSession {
        id: captureSession
        camera: Camera {
            id: camera
            active: scanner.visible && scanner.cameraRequested && permission.status === Qt.PermissionStatus.Granted && !resultSheet.visible && !cameraSelectorSheet.visible && !openFileDialog.visible && !selectedImage.visible
        }
        videoOutput: viewfinder
    }

    Settings {
        id: scanner_settings
        property string camera_id: ""
    }

    Component.onCompleted: {

        // Try to restore the previously selected camera
        for (let i = 0; i < devices.videoInputs.length; i++) {
            if (devices.videoInputs[i].id == scanner_settings.camera_id) {
                camera.cameraDevice = devices.videoInputs[i];
            }
        }
    }

    FileDialog {
        id: openFileDialog
        title: i18nc("@title:window", "Choose an Image File")
        nameFilters: [i18nc("Name filter for Image files", "Image files (*.jpeg *.jpg *.jxl *.png)")]
        currentFolder: StandardPaths.standardLocations(StandardPaths.PicturesLocation)[0]
        onAccepted: scanner.openImage(selectedFile)
    }
}
