// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
Rectangle {
    id: scene
    property bool dark: true
    radius: 24; clip: true
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: scene.dark ? "#203c57" : "#a9cfe1" }
        GradientStop { position: .5; color: scene.dark ? "#51395e" : "#d7bbdf" }
        GradientStop { position: 1; color: scene.dark ? "#68523d" : "#efc991" }
    }
    Rectangle { width: parent.width * .62; height: width; radius: width / 2; x: -width * .3; y: parent.height * .38; color: scene.dark ? "#397889" : "#7bbfcd"; opacity: .65 }
    Rectangle { width: parent.width * .48; height: width; radius: width / 2; x: parent.width * .65; y: -height * .25; color: scene.dark ? "#a2687c" : "#f2a9b5"; opacity: .65 }
    Repeater { model: Math.ceil(scene.width / 48)
        Rectangle { required property int index; x: index * 48; width: 1; height: scene.height; color: "white"; opacity: .07 }
    }
    Repeater { model: Math.ceil(scene.height / 48)
        Rectangle { required property int index; y: index * 48; height: 1; width: scene.width; color: "white"; opacity: .07 }
    }
}
