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

    // Room between two icons
    readonly property int gap: Math.max(0, Math.min(48, options.DockSpacing))
    readonly property int iconSize: {
        // The chosen size, or the largest that fits. A full dock always shrinks rather than run off the screen.
        const exact = !options.DockIconAuto;
        const largest = exact ? Math.max(16, Math.min(128, options.DockIconPx))
                              : [64, 32, 48, 64][options.DockIconSize] ?? 64;
        const sizes = [largest].concat([64, 48, 32, 24, 22, 16].filter(size => size < largest));
        for (const size of sizes) {
            const needed = count * (size + gap) + (separated ? 9 : 0) + 20;
            if (needed <= maxWidth && size + 48 <= Math.max(maxHeight, exact ? 176 : 64)) {
                return size;
            }
        }
        return 16;
    }
    readonly property int step: iconSize + gap
    readonly property int fullHeight: iconSize + 48
    // Hidden below the screen's edge until the pointer comes down to it
    readonly property bool autoHide: options.DockAutoHide
    readonly property bool tucked: autoHide && !(edge.hovered || over.hovered || ov.dragApp !== null || ov.menuOpen
                                                 || ov.to === 2 || leave.running)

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
    // With hiding on, only a thin strip counts as the dock's place, so the windows get the room.
    implicitHeight: autoHide ? 12 : fullHeight

    function local(pos) {
        const geometry = view.screen.geometry;
        return Qt.point(pos.x - geometry.x - x, pos.y - geometry.y - y - background.y);
    }

    // The bottom edge of the screen brings a hidden dock back.
    Item {
        x: -root.x
        y: root.height - 3
        width: root.view.width
        height: 3
        visible: root.autoHide
        HoverHandler {
            id: edge
        }
    }
    // It stays for a moment after the pointer has left, so that a slip of the hand does not hide it.
    Timer {
        id: leave
        interval: 400
    }
    Connections {
        target: over
        function onHoveredChanged() {
            if (!over.hovered && root.autoHide) {
                leave.restart();
            }
        }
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
        radius: Math.min(28, height / 2)
        color: "transparent"
        y: root.height - root.fullHeight + (root.tucked ? root.fullHeight : 0)
        Behavior on y {
            enabled: root.autoHide && root.ov.visible
            NumberAnimation { duration: root.ov.duration > 0 ? 150 : 0; easing.type: Easing.OutQuad }
        }

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: root.theme.surface
            opacity: Math.max(0, Math.min(100, root.options.DockOpacity)) / 100
        }
        // A little wider than the dock, so that the pointer can come up from the edge without it hiding again.
        HoverHandler {
            id: over
            margin: 16
        }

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
                    gap: root.gap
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
                    gap: root.gap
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
                gap: root.gap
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
