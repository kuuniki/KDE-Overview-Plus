// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami

// The bar at the bottom: pinned apps, running apps and the button for all apps
Item {
    id: root

    required property var ov
    required property var view
    property real maxWidth: 1000
    property real maxHeight: 200
    readonly property var theme: ov.theme
    readonly property var pinned: ov.apps.pinned
    readonly property var options: ov.configuration
    readonly property var others: options.DockShowRunning ? ov.apps.unpinnedRunning : []
    readonly property int count: pinned.length + others.length + 1
    readonly property bool separated: pinned.length > 0 && others.length > 0

    readonly property int iconSize: {
        // The chosen size, or the largest that fits. A full dock always shrinks rather than run off the screen.
        const largest = [64, 32, 48, 64][options.DockIconSize] ?? 64;
        const sizes = [64, 48, 32, 24, 22, 16].filter(size => size <= largest);
        for (const size of sizes) {
            const needed = count * (size + 16) + (separated ? 9 : 0) + 20;
            if (needed <= maxWidth && size + 48 <= Math.max(maxHeight, 64)) {
                return size;
            }
        }
        return 16;
    }
    readonly property int step: iconSize + 16

    // Where a dragged app would land, or -1
    readonly property int dropIndex: {
        const p = local(ov.dragPos);
        if (ov.dragApp === null || p.y < -20 || p.x < 0 || p.x > background.width - 10 - step) {
            return -1;
        }
        return Math.max(0, Math.min(pinned.length, Math.round((p.x - 10) / step)));
    }
    readonly property bool dropUnpins: {
        const p = local(ov.dragPos);
        return ov.dragApp !== null && ov.apps.isPinned(ov.dragApp.id)
            && p.y > -20 && p.x > background.width - 10 - step && p.x < background.width;
    }

    width: background.width
    height: implicitHeight
    implicitHeight: iconSize + 48

    function local(pos) {
        const geometry = view.screen.geometry;
        return Qt.point(pos.x - geometry.x - x, pos.y - geometry.y - y);
    }

    function drop(app) {
        if (dropUnpins) {
            ov.apps.unpin(app.id);
        } else if (dropIndex >= 0) {
            let index = dropIndex;
            const now = pinned.findIndex(other => other.id === app.id);
            if (now >= 0 && now < index) {
                index--;
            }
            ov.apps.pin(app.id, index);
        }
    }

    Rectangle {
        id: background
        width: content.width + 20
        height: root.iconSize + 36
        radius: 28
        color: root.theme.surface

        // Clicks between the icons must not close the overview.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        Row {
            id: content
            x: 10
            y: 12
            height: root.iconSize + 12

            Repeater {
                model: root.pinned
                DashItem {
                    id: pinnedItem
                    required property var modelData
                    required property int index
                    ov: root.ov
                    view: root.view
                    iconSize: root.iconSize
                    label: modelData.name
                    icon: modelData.icon
                    running: root.options.DockRunningDots && root.ov.apps.running.includes(modelData.id)
                    opacity: root.ov.isDragged(modelData) ? 0.4 : 1
                    onClicked: newWindow => root.ov.openApp(modelData, newWindow)
                    onMenu: root.view.showMenu(modelData, pinnedItem, true)
                    AppDrag {
                        ov: root.ov
                        app: pinnedItem.modelData
                    }
                }
            }

            Item {
                visible: root.separated
                width: 9
                height: parent.height
                Rectangle {
                    anchors.centerIn: parent
                    width: 1
                    height: root.iconSize
                    color: Qt.rgba(1, 1, 1, 0.15)
                }
            }

            Repeater {
                model: root.others
                DashItem {
                    id: runningItem
                    required property var modelData
                    ov: root.ov
                    view: root.view
                    iconSize: root.iconSize
                    label: modelData.name
                    icon: modelData.icon
                    running: root.options.DockRunningDots
                    onClicked: newWindow => root.ov.openApp(modelData, newWindow)
                    onMenu: root.view.showMenu(modelData, runningItem, true)
                    AppDrag {
                        ov: root.ov
                        app: runningItem.modelData
                    }
                }
            }

            DashItem {
                id: showApps
                ov: root.ov
                view: root.view
                iconSize: root.iconSize
                label: root.dropUnpins ? "Unpin" : "Show Apps"
                checked: root.ov.to === 2 || root.dropUnpins
                onClicked: root.ov.showAppsClicked()

                Grid {
                    anchors.centerIn: parent
                    visible: !root.ov.asleep
                    columns: 3
                    spacing: root.iconSize * 0.09
                    Repeater {
                        model: 9
                        Rectangle {
                            width: Math.round(root.iconSize * 0.125)
                            height: width
                            radius: width / 2
                            color: root.theme.fg
                        }
                    }
                }
            }
        }

        Rectangle {
            visible: root.dropIndex >= 0
            x: 10 + root.dropIndex * root.step - 2
            y: 18
            width: 4
            height: root.iconSize
            radius: 2
            color: root.theme.accent
        }
    }
}
