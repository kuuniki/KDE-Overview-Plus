// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import "layout.js" as Layout

// All apps, in pages
Item {
    id: root

    required property var ov
    required property var view
    property int page: 0
    readonly property var theme: ov.theme
    readonly property var apps: ov.apps.grid
    readonly property real dotsHeight: pages > 1 ? 34 : 0
    readonly property real sideWidth: Math.round(width * 0.1)

    readonly property var metrics: {
        const w = width - 2 * sideWidth;
        const h = height - 34;
        const modes = [[8, 3], [6, 4], [4, 6], [3, 8]];
        let mode = modes[0];
        let best = Infinity;
        for (const m of modes) {
            const difference = Math.abs(w / h - m[0] / m[1]);
            if (difference < best) {
                best = difference;
                mode = m;
            }
        }
        let size = 16;
        for (const s of [96, 64, 48, 32, 24, 16]) {
            if ((s + 49) * mode[0] <= w && (s + 49) * mode[1] <= h) {
                size = s;
                break;
            }
        }
        const tile = size + 49;
        const gapX = Layout.clamp((w - tile * mode[0]) / (mode[0] - 1), 0, 36);
        const gapY = Layout.clamp((h - tile * mode[1]) / (mode[1] - 1), 0, 36);
        return {
            columns: mode[0], rows: mode[1], size: size,
            stepX: tile + gapX, stepY: tile + gapY,
            x: Math.round((width - tile * mode[0] - gapX * (mode[0] - 1)) / 2),
            y: Math.round((h - tile * mode[1] - gapY * (mode[1] - 1)) / 2),
        };
    }
    readonly property int columns: metrics.columns
    readonly property int perPage: metrics.columns * metrics.rows
    readonly property int pages: Math.max(1, Math.ceil(apps.length / perPage))

    // A selected app must not stay selected on a page that is out of sight.
    onPageChanged: {
        if (view.selectedApp >= 0 && Math.floor(view.selectedApp / perPage) !== page) {
            view.selectedApp = -1;
        }
    }
    onPagesChanged: page = Math.min(page, pages - 1)

    function go(target) {
        page = Math.max(0, Math.min(pages - 1, target));
    }

    Item {
        id: strip
        property real offset: root.page
        Behavior on offset {
            enabled: root.ov.visible && root.visible
            NumberAnimation { duration: root.ov.sideDuration; easing.type: Easing.OutCubic }
        }
        x: -offset * root.width
        height: parent.height

        Repeater {
            model: root.apps
            AppTile {
                required property var modelData
                required property int index
                readonly property int slot: index % root.perPage
                readonly property int onPage: Math.floor(index / root.perPage)
                ov: root.ov
                view: root.view
                app: modelData
                iconSize: root.metrics.size
                selected: root.view.selectedApp === index
                x: onPage * root.width + root.metrics.x + (slot % root.columns) * root.metrics.stepX
                y: root.metrics.y + Math.floor(slot / root.columns) * root.metrics.stepY
                visible: Math.abs(onPage - strip.offset) < 1
                needed: root.visible && Math.abs(onPage - root.page) <= 1
                onClicked: newWindow => root.ov.openApp(modelData, newWindow)
            }
        }
    }

    component Arrow: Rectangle {
        id: arrow
        property string icon
        signal clicked()
        width: 48
        height: 48
        radius: 24
        y: (root.height - 34 - height) / 2
        color: arrowTap.pressed ? root.theme.surfaceActive : arrowHover.hovered ? root.theme.surface : "transparent"
        Kirigami.Icon {
            anchors.centerIn: parent
            width: 24
            height: 24
            source: arrow.icon
            color: root.theme.fg
            isMask: true
        }
        HoverHandler { id: arrowHover }
        TapHandler {
            id: arrowTap
            gesturePolicy: TapHandler.ReleaseWithinBounds
            onTapped: arrow.clicked()
        }
    }

    Arrow {
        icon: "go-previous-symbolic"
        x: root.sideWidth / 2 + 24
        visible: root.page > 0
        onClicked: root.go(root.page - 1)
    }
    Arrow {
        icon: "go-next-symbolic"
        x: root.width - root.sideWidth / 2 - 24 - width
        visible: root.page < root.pages - 1
        onClicked: root.go(root.page + 1)
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height - 30
        visible: root.pages > 1
        Repeater {
            model: root.pages
            Item {
                id: dot
                required property int index
                width: 26
                height: 26
                Rectangle {
                    anchors.centerIn: parent
                    width: 10
                    height: 10
                    radius: 5
                    color: root.theme.fg
                    opacity: dot.index === root.page ? 1 : 0.35
                    scale: dot.index === root.page ? 1 : 0.67
                    Behavior on scale { NumberAnimation { duration: 150 } }
                }
                TapHandler { onTapped: root.go(dot.index) }
            }
        }
    }
}
