// SPDX-License-Identifier: GPL-2.0-or-later
// A still wallpaper, standing in for the desktop that Plasma draws.
import QtQuick
import org.kde.layershell as LayerShell

Window {
    visible: true
    width: Screen.width
    height: Screen.height
    LayerShell.Window.layer: LayerShell.Window.LayerBackground
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    LayerShell.Window.scope: "desktop"

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#1b4a7a" }
            GradientStop { position: 0.55; color: "#5b3f8f" }
            GradientStop { position: 1; color: "#c2567a" }
        }
    }
    Repeater {
        model: 7
        Rectangle {
            required property int index
            x: parent.width * (0.08 + index * 0.13)
            y: parent.height * (0.2 + (index * 3 % 5) * 0.12)
            width: parent.height * 0.3
            height: width
            radius: width / 2
            color: Qt.rgba(1, 1, 1, 0.06)
        }
    }
}
