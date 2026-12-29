// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick

// The black label under windows and above dash icons
Rectangle {
    id: root
    required property var theme
    property alias text: label.text
    property real maxWidth: 400

    width: Math.ceil(Math.min(label.implicitWidth, maxWidth - 26)) + 26
    height: 33
    radius: height / 2
    color: Qt.rgba(0, 0, 0, 0.9)
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.1)

    Text {
        id: label
        anchors.fill: parent
        anchors.leftMargin: 13
        anchors.rightMargin: 13
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        textFormat: Text.PlainText
        color: "white"
        font.pixelSize: root.theme.fontSize
    }
}
