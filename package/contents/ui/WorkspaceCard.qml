// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.kwin as KWin
import "layout.js" as Layout

// One workspace: the wallpaper with rounded corners, and its windows.
Item {
    id: root

    required property var ov
    required property var view
    property var desktop: null
    property bool current: false
    property var slots: ({})
    property bool animateSlots: false
    signal clicked()

    readonly property real screenX: view.screen.geometry.x
    readonly property real screenY: view.screen.geometry.y
    // From the real screen to this card, and from the window layout to this card
    readonly property real screenScale: width / view.width
    readonly property real slotScale: width / view.cardWidthForWindows

    function windowItems() {
        const items = [];
        for (let i = 0; i < windows.count; i++) {
            const item = windows.itemAt(i);
            if (item && item.shown) {
                items.push(item);
            }
        }
        return items.sort((a, b) => a.slot.y - b.slot.y || a.slot.x - b.slot.x);
    }

    function relayout() {
        const list = [];
        for (let i = 0; i < windows.count; i++) {
            const item = windows.itemAt(i);
            if (item && item.shown) {
                const w = item.window;
                list.push({key: String(w.internalId), x: w.x, y: w.y, width: w.width, height: w.height});
            }
        }
        list.sort((a, b) => a.key < b.key ? -1 : 1);
        animateSlots = ov.visible && !ov.moving && Object.keys(slots).length > 0;
        slots = Layout.place(list, {width: view.width, height: view.space},
                             {width: view.cardWidthForWindows, height: view.cardHeightForWindows},
                             view.height, 32);
    }

    function relayoutSoon() {
        if (ov.visible) {
            Qt.callLater(relayout);
            Qt.callLater(ov.desktops.update);
        }
    }

    Connections {
        target: root.view
        function onCardHeightForWindowsChanged() {
            root.relayoutSoon();
        }
    }

    // Shown while the wallpaper is not there yet
    Rectangle {
        anchors.fill: parent
        color: "black"
        visible: root.view.wallpaperWindow === null && !root.ov.pictured
    }

    readonly property alias wallpaper: wallpaper

    KWin.WindowThumbnail {
        id: wallpaper
        anchors.fill: parent
        opacity: root.ov.pictured ? 0 : 1
        client: root.view.live ? root.view.wallpaperWindow : null
    }

    CardFrame {
        anchors.fill: parent
        opacity: root.ov.pictured ? 0 : 1
        amount: root.view.spread
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.clicked()
    }

    Rectangle {
        anchors.fill: parent
        radius: 30 * root.view.spread
        color: "transparent"
        border.width: 3
        border.color: root.theme.accent
        visible: root.ov.dragWindow !== null && dropHere
        readonly property bool dropHere: {
            const p = root.ov.dragPos;
            const view = root.view;
            const x = p.x - root.screenX, y = p.y - root.screenY;
            return x >= root.x && x < root.x + root.width && y >= root.y && y < root.y + root.height
                && !root.ov.dragWindow?.desktops.includes(root.desktop);
        }
    }
    readonly property var theme: ov.theme

    Repeater {
        id: windows
        model: KWin.WindowFilterModel {
            windowModel: root.ov.windowModel
            // The extra workspace has no desktop yet, so it has no windows.
            desktop: root.desktop
            activity: KWin.Workspace.currentActivity
            screenName: root.view.screen.name
            windowType: root.desktop ? KWin.WindowFilterModel.Normal | KWin.WindowFilterModel.Dialog : 0
            minimizedWindows: true
        }
        WindowCard {
            ov: root.ov
            view: root.view
            card: root
        }
        onItemAdded: root.relayoutSoon()
        onItemRemoved: root.relayoutSoon()
    }
}
