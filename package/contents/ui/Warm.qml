// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick

// The first search after login would have to wait for the disk: KDE's search reads over a hundred small files before
// its first answer, and every icon is read when it is first shown. On a hard disk that is easy to notice.
//
// So all of that is done once, out of sight, after login. A quiet search for each letter gets KDE's search going,
// and the icons of its results and of all apps are loaded one at a time by a window outside the screens (Instant.qml).
// After that they are in memory. Opening the overview interrupts it, and closing it continues.
//
// KDE's search reads in the background, but icons are read by KWin itself, which cannot draw the screen meanwhile.
// So they come one at a time, only once KDE's search has read its files, and with a longer break if one takes long.
Item {
    id: root

    required property var ov
    readonly property var results: ov.primaryView?.results ?? null
    readonly property var runner: results?.search ?? null
    readonly property bool free: !ov.visible && !ov.starting && !ov.posing
    property bool begun: false
    readonly property bool done: letter === "" && letters.length === 0 && icons.length === 0 && icon === null
    property var letters: "abcdefghijklmnopqrstuvwxyz".split("")
    // The letter that is being searched for, and since when
    property string letter: ""
    property double asked: 0
    // [{source, large}], the icons that are still to be drawn, and the one being drawn
    property var icons: []
    property var icon: null
    property var seen: ({})
    property double lastStep: 0
    // Icons wait until then.
    property double resume: 0

    function add(source, large, name) {
        if (source && !seen[name]) {
            seen[name] = true;
            icons = icons.concat([{source: source, large: large}]);
        }
    }

    function addApps() {
        for (const app of ov.apps.all) {
            add(app.icon, true, app.id);
        }
    }

    function finishLetter() {
        for (const group of runner.groups) {
            add(results.groupIcon(group.name), false, group.name);
            for (const item of group.items) {
                add(item.icon, false, group.name + "/" + item.title);
            }
        }
        letter = "";
    }

    onFreeChanged: {
        lastStep = 0;
        if (!free && letter !== "") {
            letters = [letter].concat(letters);
            letter = "";
            // Unless something was typed already
            if (ov.askedText === "" && runner) {
                runner.text = "";
            }
        }
    }

    function step() {
        const now = Date.now();
        if (lastStep > 0 && now - lastStep > 150) {
            // The icon before took long, so the disk is slow or busy.
            resume = now + 1000;
        }
        lastStep = now;

        if (letter !== "" && (now - asked > 100 && !runner.busy || now - asked > 10000)) {
            finishLetter();
        }
        if (letter === "" && runner) {
            if (letters.length > 0) {
                letter = letters[0];
                letters = letters.slice(1);
                asked = now;
                runner.text = letter;
            } else if (runner.text !== "") {
                runner.text = "";
            }
        }
        if (letters.length < 25 && now >= resume) {
            icon = icons.length > 0 ? icons[0] : null;
            icons = icons.slice(1);
        }
    }

    Timer {
        interval: 50
        repeat: true
        running: root.begun && root.free && !root.done
        onTriggered: root.step()
    }

    // The picture of the overview comes first.
    Timer {
        interval: 3000
        running: true
        onTriggered: {
            root.addApps();
            root.begun = true;
        }
    }

    // Newly installed apps
    Connections {
        target: root.begun ? root.ov.apps : null
        function onAllChanged() {
            root.addApps();
        }
    }
}
