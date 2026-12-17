// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.kirigami as K
Item {
    id: surface
    property Theme theme: Theme {}
    property bool frosted: false
    property real frostedBlurRadius: 10
    property Item backdropItem: null
    property real radius: Tokens.panelRadius
    property point origin: Qt.point(0,0)
    function updateOrigin() { if (backdropItem) origin=mapToItem(backdropItem,0,0); }
    onXChanged: updateOrigin()
    onYChanged: updateOrigin()
    onWidthChanged: updateOrigin()
    onBackdropItemChanged: Qt.callLater(updateOrigin)
    ShaderEffectSource { id: scene; visible:false; sourceItem: (surface.frosted || surface.theme.translucent) && surface.theme.shaderEnabled ? surface.backdropItem : null; live:true; hideSource:false; smooth:true }
    ShaderEffect {
        objectName: surface.objectName + "Blur"
        anchors.fill:parent
        visible:(surface.frosted || surface.theme.translucent) && surface.theme.shaderEnabled && surface.backdropItem !== null
        property var source:scene
        property vector2d surfaceSize:Qt.vector2d(width,height)
        property vector2d sceneSize:Qt.vector2d(surface.backdropItem ? surface.backdropItem.width : 1,surface.backdropItem ? surface.backdropItem.height : 1)
        property vector4d sceneRect:Qt.vector4d(surface.origin.x/sceneSize.x,surface.origin.y/sceneSize.y,width/sceneSize.x,height/sceneSize.y)
        property real cornerRadius:surface.radius
        property real refraction:surface.frosted ? 0 : surface.theme.glassRefraction
        property real blurRadius:surface.frostedBlurRadius
        fragmentShader:Qt.resolvedUrl(surface.frosted ? "frosted.frag.qsb" : "surface.frag.qsb")
    }
    K.ShadowedRectangle {
        anchors.fill:parent; radius:surface.radius
        color:Qt.alpha(surface.theme.windowColor, !surface.theme.shaderEnabled ? 1 : surface.frosted ? (surface.theme.dark ? .82 : .84) : !surface.theme.translucent ? 1 : surface.theme.glass ? (surface.theme.dark ? .66 : .58) : (surface.theme.dark ? .75 : .72))
        border.width:!surface.frosted && surface.theme.glass ? 0 : 1; border.color:Qt.alpha(surface.theme.textColor,.12)
        shadow.size: 12
        shadow.yOffset: 4
        shadow.color: Qt.rgba(0, 0, 0, surface.theme.dark ? .30 : .16)
    }
    NativeRim { anchors.fill:parent; radius:surface.radius; visible:!surface.frosted && surface.theme.glass }
}
