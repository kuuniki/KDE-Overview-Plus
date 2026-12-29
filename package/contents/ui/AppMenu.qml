// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick

// Right-click menu of an app
Item {
    id: root

    required property var ov
    readonly property var theme: ov.theme
    property var app: null
    property bool above: true
    property real anchorX: 0
    property real anchorY: 0
    property var entries: []

    visible: false
    onVisibleChanged: ov.menuOpen = visible

    function show(target, item, openAbove) {
        app = target;
        above = openAbove;
        const top = item.mapToItem(root, item.width / 2, openAbove ? 0 : item.height);
        anchorX = top.x;
        anchorY = top.y;

        const apps = ov.apps;
        const windows = apps.windowsOf(app.id);
        const list = windows.map(w => ({text: w.caption, run: () => ov.activateWindow(w)}));
        if (list.length > 0) {
            list.push(null);
        }
        list.push({text: windows.length > 0 ? "New Window" : "Open", run: () => ov.openApp(target, true)});
        for (const action of apps.actions(app)) {
            list.push({text: action.text, run: () => {
                apps.launchAction(target, action);
                ov.close();
            }});
        }
        list.push(null);
        const pinned = apps.isPinned(app.id);
        list.push({text: pinned ? "Unpin" : "Pin to Dash", run: () => pinned ? apps.unpin(target.id) : apps.pin(target.id)});
        if (windows.length > 0) {
            list.push(null);
            list.push({text: windows.length > 1 ? "Close " + windows.length + " Windows" : "Close Window",
                       run: () => windows.forEach(w => w.closeWindow())});
        }
        entries = list;
        visible = true;
    }

    function close() {
        visible = false;
    }

    Connections {
        target: root.ov
        function onToChanged() {
            root.close();
        }
        function onSearchTextChanged() {
            root.close();
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: root.close()
        onWheel: root.close()
    }

    Rectangle {
        id: box
        readonly property real margin: 12
        width: 280
        height: column.height + 12
        radius: 18
        color: "#36363a"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)
        x: Math.round(Math.max(margin, Math.min(root.width - width - margin, root.anchorX - width / 2)))
        y: Math.round(Math.max(margin, Math.min(root.height - height - margin,
            root.above ? root.anchorY - height - 18 : root.anchorY + 6)))

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        Column {
            id: column
            x: 6
            y: 6
            width: parent.width - 12
            Repeater {
                model: root.entries
                Item {
                    id: entry
                    required property var modelData
                    width: column.width
                    height: modelData ? 36 : 13
                    Rectangle {
                        visible: !entry.modelData
                        anchors.verticalCenter: parent.verticalCenter
                        x: 12
                        width: parent.width - 24
                        height: 1
                        color: root.theme.line
                    }
                    Rectangle {
                        visible: entry.modelData !== null
                        anchors.fill: parent
                        radius: 12
                        color: tap.pressed ? "#58585e" : hover.hovered ? "#4a4a4f" : "transparent"
                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            text: entry.modelData ? entry.modelData.text : ""
                            color: root.theme.fg
                            font.pixelSize: root.theme.fontSize
                        }
                        HoverHandler { id: hover }
                        TapHandler {
                            id: tap
                            gesturePolicy: TapHandler.ReleaseWithinBounds
                            onTapped: {
                                const run = entry.modelData.run;
                                root.close();
                                run();
                            }
                        }
                    }
                }
            }
        }
    }
}
