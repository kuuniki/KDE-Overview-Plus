// SPDX-License-Identifier: GPL-2.0-or-later
import QtCore
import QtQuick
import org.kde.kwin as KWin

// Finished pictures of the icons of all apps.
//
// KDE's icon item reads its icon anew each time it moves to another window, also while it is hidden, and that is what
// happens on every opening. With a few hundred apps KWin stood still for over a tenth of a second then.
// So every icon is drawn once, out of sight (Warm.qml and Instant.qml), and that picture is shown from then on.
Item {
    id: root

    required property var ov
    // The finished pictures, by name and size. Each is what grabToImage gave: a copy of only its image gets lost.
    property var images: ({})
    // What has been asked for and is not drawn yet: [{source, pixels, key}]
    property var wanted: []
    property var known: ({})
    // Nothing is asked for before all sizes are settled.
    property bool begun: false
    onBegunChanged: renewed()
    property string look: ""

    function keyOf(source, pixels) {
        return pixels + " " + source;
    }

    function want(source, pixels) {
        const key = keyOf(source, pixels);
        if (!begun || source === "" || pixels <= 0 || known[key]) {
            return;
        }
        known[key] = true;
        wanted = wanted.concat([{source: source, pixels: pixels, key: key}]);
    }

    function keep(key, result) {
        if (known[key]) {
            const now = Object.assign({}, images);
            now[key] = result;
            images = now;
        }
    }

    function next() {
        const icon = wanted[0] ?? null;
        wanted = wanted.slice(1);
        return icon;
    }

    // Another icon theme makes the pictures out of date. KWin does not tell, so KDE's settings are read after closing.
    function check() {
        const now = [global.value("Theme", ""), defaults.value("Theme", "")].join("/");
        if (look !== "" && now !== look) {
            known = {};
            wanted = [];
            images = {};
            renewed();
        }
        look = now;
    }
    // Time to ask, or to ask again
    signal renewed()

    readonly property string folder: StandardPaths.writableLocation(StandardPaths.ConfigLocation)
    // Only read, never written: nothing is stored in them.
    property Settings global: null
    property Settings defaults: null
    Component {
        id: reader
        Settings { category: "Icons" }
    }
    function read() {
        global?.destroy();
        defaults?.destroy();
        global = reader.createObject(root, {location: folder + "/kdeglobals"});
        defaults = reader.createObject(root, {location: folder + "/kdedefaults/kdeglobals"});
        check();
    }

    Timer {
        id: later
        interval: 1000
        onTriggered: root.read()
    }
    Connections {
        target: root.ov
        function onRunningChanged() {
            if (root.ov.running) {
                later.stop();
            } else {
                later.restart();
            }
        }
    }
    Component.onCompleted: read()
}
