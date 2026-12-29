// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami

// An app with its name, for the app grid and the search page
Item {
    id: root

    required property var ov
    required property var view
    property var app: null
    property int iconSize: 96
    property bool selected: false
    readonly property var theme: ov.theme
    signal clicked(bool newWindow)

    width: iconSize + 49
    height: iconSize + 49

    Rectangle {
        anchors.fill: parent
        radius: 24
        color: tap.pressed ? root.theme.surfaceActive
             : hover.hovered || root.selected ? root.theme.surface : "transparent"
        Behavior on color {
            // Not while searching: every step of it is one more full frame, and holds up the next results.
            enabled: !root.ov.searching
            ColorAnimation { duration: 100 }
        }
    }

    Kirigami.Icon {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 12
        width: root.iconSize
        height: root.iconSize
        roundToIconSize: false
        source: root.app ? root.app.icon : ""
        opacity: root.ov.isDragged(root.app) ? 0.4 : 1
    }

    Text {
        x: 8
        y: 12 + root.iconSize + 6
        width: parent.width - 16
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        textFormat: Text.PlainText
        // The full name appears on hover.
        wrapMode: hover.hovered || root.selected ? Text.Wrap : Text.NoWrap
        maximumLineCount: hover.hovered || root.selected ? 2 : 1
        lineHeight: 0.95
        text: root.app ? root.app.name : ""
        color: root.theme.fg
        font.pixelSize: root.theme.fontSize
    }

    Rectangle {
        width: 5
        height: 5
        radius: 2.5
        color: root.theme.fg
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - 7
        visible: root.app !== null && root.ov.apps.running.includes(root.app.id)
    }

    HoverHandler {
        id: hover
    }
    TapHandler {
        id: tap
        gesturePolicy: TapHandler.DragThreshold
        onTapped: point => root.clicked(point.modifiers & Qt.ControlModifier)
    }
    TapHandler {
        acceptedButtons: Qt.MiddleButton
        onTapped: root.clicked(true)
    }
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: root.view.showMenu(root.app, root, false)
    }
    AppDrag {
        ov: root.ov
        app: root.app
    }
}
