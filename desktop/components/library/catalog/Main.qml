// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import org.sequoia.components 1.0 as S
C.ApplicationWindow {
    id: catalog
    objectName: "componentCatalog"
    visible: true; width: 1500; height: 1080; minimumWidth: 900; minimumHeight: 680
    title: qsTr("Sequoia Component Library")
    color: chrome.windowColor
    readonly property string detectedMaterial: S.Desktop.material
    property string section: "Pill"
    property string previewMaterial: "glass"
    property string previewMode: "dark"
    property string notice: qsTr("Try the controls. These samples never change your desktop settings.")
    readonly property var sections: ["Pill", "Circle", "Rounded rectangle", "Rounded square", "Freeform"]
    property S.Theme chrome: S.Theme { mode: catalog.previewMode; material: "solid" }
    function revealItem(item) {
        const point = item.mapToItem(scroll.contentItem.contentItem, 0, 0);
        scroll.contentItem.contentY = Math.max(0, Math.min(point.y - 100, scroll.contentItem.contentHeight - scroll.availableHeight));
    }
    font.family: "Sans Serif"; font.pixelSize: 13
    Rectangle {
        id: sidebar
        width: 214; anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
        color: catalog.previewMode === "dark" ? "#22212e" : "#e8e2ee"
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 18; spacing: 6
            C.Label { text: "SEQUOIA"; color: catalog.chrome.mutedColor; font.pixelSize: 12; font.letterSpacing: 3; font.bold: true; Layout.topMargin: 12 }
            C.Label { text: "Component\nlibrary"; color: catalog.chrome.textColor; font.pixelSize: 26; font.weight: Font.DemiBold; Layout.bottomMargin: 16 }
            C.ScrollView {
                id: navigationScroll
                Layout.fillWidth: true; Layout.fillHeight: true
                contentWidth: availableWidth; clip: true
                C.ScrollBar.horizontal.policy: C.ScrollBar.AlwaysOff
                ColumnLayout {
                    width: navigationScroll.availableWidth; spacing: 6
            Repeater { model: catalog.sections
                S.NavigationItem {
                    required property string modelData
                    Layout.fillWidth: true; theme: catalog.chrome
                    text: modelData; highlighted: catalog.section === modelData
                    onClicked: catalog.section = modelData
                }
            }
            }
            }
            C.Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Live component playground\nThree materials · two modes"; color: catalog.chrome.mutedColor; font.pixelSize: 11; lineHeight: 1.5 }
        }
    }
    ColumnLayout {
        anchors.left: sidebar.right; anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
        anchors.margins: 24; spacing: 16
        RowLayout {
            Layout.fillWidth: true; spacing: 16
            C.Label { Layout.fillWidth: true; text: catalog.section; color: catalog.chrome.textColor; font.pixelSize: 24; font.weight: Font.DemiBold }
            ColumnLayout {
                spacing: 5
                C.Label { text: qsTr("Material"); color: catalog.chrome.mutedColor; font.pixelSize: 11 }
                S.ThemeSelector {
                    objectName: "catalog-material-selector"
                    Layout.preferredWidth: 172; theme: catalog.chrome; backdropItem: sidebar
                    Accessible.name: qsTr("Preview material")
                    model: [{name:"Solid",value:"solid"},{name:"Transparent",value:"transparent"},{name:"Glass",value:"glass"}]
                    currentIndex: ["solid","transparent","glass"].indexOf(catalog.previewMaterial)
                    onActivated: catalog.previewMaterial = model[currentIndex].value
                }
            }
            ColumnLayout {
                spacing: 5
                C.Label { text: qsTr("Appearance"); color: catalog.chrome.mutedColor; font.pixelSize: 11 }
                S.ThemeSelector {
                    objectName: "catalog-mode-selector"
                    Layout.preferredWidth: 130; theme: catalog.chrome; backdropItem: sidebar
                    Accessible.name: qsTr("Preview color mode")
                    model: [{name:"Light",value:"light"},{name:"Dark",value:"dark"}]
                    currentIndex: catalog.previewMode === "light" ? 0 : 1
                    onActivated: catalog.previewMode = model[currentIndex].value
                }
            }
        }
        Item {
            id: stage
            Layout.fillWidth: true; Layout.fillHeight: true
            TestBackground { id: scenery; anchors.fill: parent; dark: catalog.previewMode === "dark" }
            C.ScrollView {
                id: scroll
                anchors.fill: parent; clip: true
                contentWidth: availableWidth
                C.ScrollBar.horizontal.policy: C.ScrollBar.AlwaysOff
                Item {
                    width: scroll.availableWidth
                    implicitHeight: sample.implicitHeight + 64
                    ComponentSample {
                        id: sample
                        objectName: "sample-" + material + "-" + colorMode
                        x: (parent.width - width) / 2; y: 32
                        width: Math.min(940, parent.width - 64); height: implicitHeight
                        material: catalog.previewMaterial; colorMode: catalog.previewMode
                        section: catalog.section; scene: scenery
                        onActed: function(message) { catalog.notice = message; }
                    }
                }
            }
            Connections { target: catalog; function onSectionChanged() { scroll.contentItem.contentY = 0; } }
        }
        C.Label { Layout.fillWidth: true; text: catalog.notice; color: catalog.chrome.mutedColor; font.pixelSize: 12; wrapMode: Text.WordWrap }
    }
}
