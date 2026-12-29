// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.kwin as KWin

// Small workspaces at the top, shown when there are more than two
Item {
    id: root

    required property var ov
    required property var view
    readonly property var theme: ov.theme
    readonly property real thumbHeight: height - 12
    readonly property real thumbWidth: Math.round(thumbHeight * view.aspect)
    readonly property real step: thumbWidth + 6

    width: ov.desktops.count * step + 6

    function indexAt(x, y) {
        if (y < 0 || y > height || x < 0 || x > width) {
            return -1;
        }
        return Math.min(ov.desktops.count - 1, Math.floor(x / step));
    }

    Repeater {
        model: root.ov.desktops.rows
        Rectangle {
            id: thumb
            required property int index
            readonly property var desktop: root.ov.desktops.list[index] ?? null
            readonly property real k: width / root.view.width
            x: 6 + index * root.step
            y: 6
            width: root.thumbWidth
            height: root.thumbHeight
            radius: 4
            color: root.theme.strip
            clip: true

            Repeater {
                model: KWin.WindowFilterModel {
                    windowModel: root.ov.windowModel
                    desktop: thumb.desktop
                    activity: KWin.Workspace.currentActivity
                    screenName: root.view.screen.name
                    windowType: thumb.desktop ? KWin.WindowFilterModel.Normal | KWin.WindowFilterModel.Dialog : 0
                    minimizedWindows: false
                }
                KWin.WindowThumbnail {
                    required property var window
                    client: root.view.live ? window : null
                    visible: root.ov.apps.isAppWindow(window)
                    x: (window.x - root.view.screen.geometry.x) * thumb.k
                    y: (window.y - root.view.screen.geometry.y) * thumb.k
                    z: window.stackingOrder
                    width: window.width * thumb.k
                    height: window.height * thumb.k
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: 4
                color: "transparent"
                border.width: 2
                border.color: root.theme.accent
                z: 1e6
                visible: root.ov.dragWindow !== null && root.indexAt(
                    root.ov.dragPos.x - root.view.screen.geometry.x - root.x,
                    root.ov.dragPos.y - root.view.screen.geometry.y - root.y) === thumb.index
            }

            TapHandler {
                onTapped: root.view.clickDesktop(thumb.index)
            }
        }
    }

    // Outline of the current workspace
    Rectangle {
        x: 3 + root.view.scroll * root.step
        y: 3
        width: root.thumbWidth + 6
        height: root.thumbHeight + 6
        radius: 8
        color: "transparent"
        border.width: 3
        border.color: root.theme.accent
    }
}
