// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick

// One icon in the dash
Item {
    id: root

    required property var ov
    required property var view
    required property real iconSize
    // Room between two icons
    property real gap: 16
    property string label: ""
    property var icon: null
    property bool running: false
    property bool checked: false
    property bool hoverable: true
    readonly property var theme: ov.theme
    readonly property bool hovered: hover.hovered
    signal clicked(bool newWindow)
    signal menu()

    function choose() {
        clicked(false);
    }

    width: iconSize + gap
    height: iconSize + 12

    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: root.gap >= 4 ? 2 : 0
        anchors.rightMargin: anchors.leftMargin
        radius: Math.min(16, width / 2)
        color: tap.pressed ? root.theme.surfaceActive
             : root.checked ? root.theme.surfaceChecked
             : root.hovered && root.hoverable ? root.theme.surfaceHover : "transparent"
        Behavior on color {
            ColorAnimation { duration: 100 }
        }
    }

    AppIcon {
        ov: root.ov
        view: root.view
        needed: root.view.primary
        anchors.centerIn: parent
        width: root.iconSize
        height: root.iconSize
        icon: root.icon
        visible: root.icon !== null && !root.ov.asleep
    }

    Rectangle {
        width: 5
        height: 5
        radius: 2.5
        color: root.theme.fg
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - 5
        visible: root.running && !root.ov.asleep
    }

    HoverHandler {
        id: hover
        onHoveredChanged: {
            if (hovered && !root.ov.menuOpen) {
                labelDelay.restart();
            } else {
                labelDelay.stop();
                pill.shown = false;
            }
        }
    }

    Timer {
        id: labelDelay
        interval: 300
        onTriggered: pill.shown = true
    }

    TapHandler {
        id: tap
        acceptedButtons: Qt.LeftButton
        gesturePolicy: TapHandler.DragThreshold
        onTapped: point => {
            pill.shown = false;
            root.clicked(point.modifiers & Qt.ControlModifier);
        }
    }
    TapHandler {
        acceptedButtons: Qt.MiddleButton
        onTapped: root.clicked(true)
    }
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: {
            labelDelay.stop();
            pill.shown = false;
            root.menu();
        }
    }

    Pill {
        id: pill
        property bool shown: false
        theme: root.theme
        text: root.label
        x: Math.round((root.width - width) / 2)
        y: -height - 14
        // Never together with the right-click menu, which opens at the same place.
        opacity: shown && root.ov.dragApp === null && !root.ov.menuOpen ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation { duration: pill.shown ? 150 : 100; easing.type: Easing.OutQuad }
        }
    }
}
