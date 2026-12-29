// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.kwin as KWin
import "layout.js" as Layout

Item {
    id: root

    required property var ov
    required property var view
    required property var card
    required property var window

    readonly property bool shown: ov.apps.isAppWindow(window)
    readonly property bool dragged: ov.dragWindow === window
    readonly property var theme: ov.theme
    readonly property var slot: card.slots[String(window.internalId)]
        ?? ({x: window.x - card.screenX, y: window.y - card.screenY, width: window.width, height: window.height})
    readonly property point slotCenter: Qt.point(slot.x + slot.width / 2, slot.y + slot.height / 2)

    property real slotX: slot.x
    property real slotY: slot.y
    property real slotWidth: slot.width
    property real slotHeight: slot.height
    Behavior on slotX {
        enabled: root.card.animateSlots
        NumberAnimation { duration: root.ov.shortDuration; easing.type: Easing.OutQuad }
    }
    Behavior on slotY {
        enabled: root.card.animateSlots
        NumberAnimation { duration: root.ov.shortDuration; easing.type: Easing.OutQuad }
    }
    Behavior on slotWidth {
        enabled: root.card.animateSlots
        NumberAnimation { duration: root.ov.shortDuration; easing.type: Easing.OutQuad }
    }
    Behavior on slotHeight {
        enabled: root.card.animateSlots
        NumberAnimation { duration: root.ov.shortDuration; easing.type: Easing.OutQuad }
    }

    readonly property real spread: window.minimized ? 1 : view.spread
    readonly property real k: card.slotScale
    readonly property real s: card.screenScale

    x: Layout.lerp((window.x - card.screenX) * s, slotX * k, spread)
    y: Layout.lerp((window.y - card.screenY) * s, slotY * k, spread)
    width: Layout.lerp(window.width * s, slotWidth * k, spread)
    height: Layout.lerp(window.height * s, slotHeight * k, spread)
    z: window.stackingOrder
    visible: shown && opacity > 0
    opacity: dragged ? 0 : window.minimized ? view.spread : 1

    readonly property bool ready: view.spread === 1 && card.current && !ov.dragWindow
    readonly property bool active: ready && (hover.hovered || closeHover.hovered || view.selectedWindow === window)
    readonly property real grow: active ? (Math.max(width, height) + 10) / Math.max(width, height) : 1

    Connections {
        target: root.window
        function onFrameGeometryChanged() {
            root.card.relayoutSoon();
        }
        function onSkipTaskbarChanged() {
            root.card.relayoutSoon();
        }
    }

    Item {
        id: preview
        anchors.fill: parent
        scale: root.grow
        Behavior on scale {
            enabled: root.ready
            NumberAnimation { duration: root.ov.shortDuration; easing.type: Easing.OutQuad }
        }

        KWin.WindowThumbnail {
            anchors.fill: parent
            client: root.view.live ? root.window : null
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -4
            radius: 12
            color: "transparent"
            border.width: 3
            border.color: root.theme.accent
            visible: root.ready && root.view.selectedWindow === root.window
        }
    }

    HoverHandler {
        id: hover
    }

    TapHandler {
        acceptedButtons: Qt.LeftButton
        onTapped: {
            if (root.card.current || root.ov.to === 2) {
                root.ov.activateWindow(root.window);
            } else {
                root.card.clicked();
            }
        }
    }

    TapHandler {
        acceptedButtons: Qt.MiddleButton
        onTapped: root.window.closeWindow()
    }

    // A right-click on a window does nothing. Without this it would reach the background and close the overview.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
    }

    DragHandler {
        id: drag
        target: null
        enabled: root.view.spread === 1
        onActiveChanged: {
            if (active) {
                root.ov.dragWindow = root.window;
            } else if (root.ov.dragWindow === root.window) {
                const pos = root.ov.dragPos;
                root.ov.dragWindow = null;
                root.ov.dropWindow(root.window, pos);
            }
        }
        onCentroidChanged: {
            if (active) {
                const p = root.view.mapFromItem(null, centroid.scenePosition.x, centroid.scenePosition.y);
                root.ov.dragPos = Qt.point(p.x + root.card.screenX, p.y + root.card.screenY);
            }
        }
    }

    Kirigami.Icon {
        width: 64
        height: 64
        roundToIconSize: false
        source: root.window.icon
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * (1 + (root.grow - 1) / 2) - height * 0.7
        scale: root.ov.iconVisibility
        visible: scale > 0
    }

    Pill {
        theme: root.theme
        text: root.window.caption
        maxWidth: Math.max(root.width, 200)
        x: (root.width - width) / 2
        y: parent.height * (1 + (root.grow - 1) / 2) + 64 * 0.3 + 6
        opacity: root.active ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation { duration: root.ov.shortDuration; easing.type: Easing.OutQuad }
        }
    }

    Rectangle {
        id: closeButton
        width: 42
        height: 42
        radius: 21
        x: root.width * (1 + (root.grow - 1) / 2) - 21
        y: -root.height * (root.grow - 1) / 2 - 21
        color: closeTap.pressed ? "#5b5b64" : closeHover.hovered ? "#4e4e56" : "#3f3f46"
        opacity: root.active && root.window.closeable ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation { duration: root.ov.shortDuration; easing.type: Easing.OutQuad }
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: 22
            height: 22
            source: "window-close-symbolic"
            color: root.theme.fg
            isMask: true
        }
        HoverHandler {
            id: closeHover
        }
        TapHandler {
            id: closeTap
            gesturePolicy: TapHandler.ReleaseWithinBounds
            onTapped: root.window.closeWindow()
        }
    }
}
