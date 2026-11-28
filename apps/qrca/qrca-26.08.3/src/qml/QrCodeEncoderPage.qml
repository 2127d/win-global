/* SPDX-FileCopyrightText: 2019 Jonah Brüchert <jbb@kaidan.im>
 * SPDX-License-Identifier: GPL-3.0-or-later */
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import QtQuick.Dialogs
import org.kde.kirigami as Kirigami
import org.kde.qrca
import org.kde.prison as Prison
import org.sequoia.components as Sequoia

Kirigami.ScrollablePage {
    id: page
    objectName: "createPage"
    title: i18n("Create a QR Code")
    globalToolBarStyle: Kirigami.ApplicationHeaderStyle.None
    padding: 24
    background: Item {}
    property Sequoia.Theme theme: applicationWindow().theme
    function exportCode(path) {
        if (!inputText.text.trim().length || !(code.minimumWidth > 0)) return;
        codeCanvas.grabToImage(result => {
            if (!result.saveToFile(path)) applicationWindow().passiveNotification(i18n("QR code could not be saved."));
        }, Qt.size(1024, 1024));
    }
    FileDialog {
        id: fileDialog
        title: i18n("Save QR Code")
        defaultSuffix: "png"
        nameFilters: [i18n("PNG image (*.png)")]
        fileMode: FileDialog.SaveFile
        onAccepted: page.exportCode(selectedFile)
    }
    ColumnLayout {
        spacing: 20
        width: page.availableWidth
        ColumnLayout {
            Layout.fillWidth: true; Layout.maximumWidth: 960; Layout.alignment: Qt.AlignHCenter
            spacing: 6
            Kirigami.Heading { color: page.theme.textColor; text: i18n("Create a QR code"); level: 1 }
            Controls.Label { text: i18n("Turn a link or a message into something shareable."); color: page.theme.mutedColor; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        }
        GridLayout {
            Layout.fillWidth: true; Layout.maximumWidth: 960; Layout.alignment: Qt.AlignHCenter
            columns: page.availableWidth >= 700 ? 2 : 1
            columnSpacing: 20; rowSpacing: 20
            Controls.Control {
                Layout.fillWidth: true; Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: 440
                padding: 24
                background: Sequoia.Panel { theme: page.theme }
                contentItem: ColumnLayout {
                    spacing: 16
                    Kirigami.Heading { color: page.theme.textColor; text: i18n("Your content"); level: 2 }
                    Controls.Label { text: i18n("Enter a website, Wi-Fi code, or plain text."); color: page.theme.mutedColor; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                    Controls.ScrollView {
                        Layout.fillWidth: true; Layout.preferredHeight: 152
                        Controls.TextArea {
                            id: inputText
                            objectName: "encodeInput"
                            text: Qrca.encodeText
                            placeholderText: i18n("Type or paste here…")
                            wrapMode: TextEdit.Wrap
                            selectByMouse: true
                            color: page.theme.textColor
                            padding: 16
                            background: Sequoia.Panel { theme: page.theme; radius: 18; emphasized: inputText.activeFocus; color: Qt.alpha(page.theme.buttonColor, page.theme.glass ? .5 : 1) }
                        }
                    }
                    Sequoia.ActionPill { theme: page.theme; text: i18n("Clear"); icon.name: "edit-clear"; enabled: inputText.text.length > 0; onClicked: inputText.clear() }
                    Controls.Label { text: i18n("The preview updates as you type."); font.pointSize: 9; color: page.theme.mutedColor; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                }
            }
            Controls.Control {
                Layout.fillWidth: true; Layout.preferredWidth: 400
                padding: 24
                background: Sequoia.Panel { theme: page.theme }
                contentItem: ColumnLayout {
                    spacing: 18
                    Kirigami.Heading { color: page.theme.textColor; text: i18n("Preview"); level: 2 }
                    Rectangle {
                        Layout.fillWidth: true; Layout.maximumWidth: 320; Layout.preferredHeight: width; Layout.alignment: Qt.AlignHCenter
                        radius: 20; color: "white"
                        Rectangle {
                            id: codeCanvas
                            objectName: "qrExportCanvas"
                            anchors.fill: parent; anchors.margins: 12
                            color: "white"
                            visible: inputText.text.trim().length > 0 && code.minimumWidth > 0
                            Prison.Barcode {
                                id: code
                                anchors.fill: parent; anchors.margins: 16
                                barcodeType: Prison.Barcode.QRCode
                                content: inputText.text
                                foregroundColor: "black"; backgroundColor: "white"
                            }
                        }
                        Controls.Label {
                            anchors.centerIn: parent; width: parent.width - 40
                            horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                            color: "#626873"
                            visible: !codeCanvas.visible
                            text: inputText.text.length ? i18n("This content is too large for a QR code.") : i18n("Your QR code will appear here")
                        }
                    }
                    Flow {
                        Layout.fillWidth: true; spacing: 10
                        Sequoia.ActionPill { objectName: "saveQr"; theme: page.theme; text: i18n("Save image…"); icon.name: "document-save"; enabled: codeCanvas.visible; onClicked: fileDialog.open() }
                        Sequoia.ActionPill { objectName: "copyQr"; theme: page.theme; text: i18n("Copy"); icon.name: "edit-copy"; enabled: codeCanvas.visible; onClicked: codeCanvas.grabToImage(result => { Qrca.copyImageToClipboard(result.image); applicationWindow().passiveNotification(i18n("QR code copied.")); }, Qt.size(1024, 1024)) }
                    }
                }
            }
        }
    }
}
