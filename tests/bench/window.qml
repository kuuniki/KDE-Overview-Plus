// SPDX-License-Identifier: GPL-2.0-or-later
// A window that never repaints, so that every frame KWin draws during a benchmark belongs to the overview.
// Started as: <app name> window.qml -- "kde.org;Title;#colour;width;height"
import QtQuick

Window {
    id: root
    readonly property var spec: (Qt.application.arguments[Qt.application.arguments.length - 1] || "kde.org;Window;#3daee9;900;600").split(";")
    title: spec[1]
    width: Number(spec[3])
    height: Number(spec[4])
    // The app id is made of the domain and the program's name when the window is first shown.
    Component.onCompleted: {
        Application.domain = spec[0];
        visible = true;
    }
    color: "#fcfcfc"

    Rectangle {
        width: parent.width
        height: 48
        color: root.spec[2]
        Text {
            anchors.verticalCenter: parent.verticalCenter
            x: 16
            text: root.title
            color: "white"
            font.pixelSize: 20
            font.bold: true
        }
    }
    Column {
        x: 24
        y: 72
        spacing: 14
        Repeater {
            model: Math.floor((root.height - 96) / 30)
            Rectangle {
                required property int index
                width: (root.width - 48) * (0.35 + 0.6 * ((index * 37) % 10) / 10)
                height: 16
                radius: 4
                color: index % 5 === 0 ? root.spec[2] : "#d6d9dc"
            }
        }
    }
}
