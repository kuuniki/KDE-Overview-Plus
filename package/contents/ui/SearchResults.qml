// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami

// The search page: apps in a row, everything else in cards
Item {
    id: root

    required property var ov
    required property var view
    property bool active: false
    // Drawn out of sight with made-up results (see "priming" in main.qml)
    property bool priming: false
    readonly property var madeUp: [{name: "Windows", kind: 0, items: [
        {part: -1, row: 0, title: "Window", subtext: "Activate running window", icon: "preferences-system-windows"},
        {part: -1, row: 1, title: "Window", subtext: "Activate running window", icon: "preferences-system-windows"}]}]
    readonly property var theme: ov.theme
    readonly property var search: runner.item

    // The page is always dark, so one-coloured icons have to be light in a light colour scheme too.
    Kirigami.Theme.inherit: false
    Kirigami.Theme.textColor: theme.fg

    readonly property int maxApps: Math.max(1, Math.floor((width + 30) / 175))
    readonly property var apps: active ? ov.apps.search(ov.searchText).slice(0, maxApps)
                                       : priming ? ov.apps.all.slice(0, maxApps) : []
    readonly property string key: ov.searchText.trim()
    // The answers KDE's search gave to earlier searches, by what was typed. A search that was made before
    // shows them at once, in the same frame as the apps, and they are replaced when the new answer is there.
    // They are only kept in memory, until logout.
    readonly property bool remembering: ov.configuration.SearchRemember
    property var remembered: ({})
    property int rememberedCount: 0
    // What is on screen. It only ever changes as a whole: to a remembered answer, or to a finished new one.
    // While a new answer is on its way, the one before stays.
    property var shown: []
    // The text whose finished answer is on screen. Only then can a result be opened.
    property string settledFor: ""
    // What has been typed, which is ahead of "key" while a letter is held back
    readonly property string asked: ov.askedText.trim()
    // The finished answer for held letters, to be shown the moment they appear
    property var ready: null
    readonly property bool answered: settledFor === key
    readonly property var groups: active ? shown : priming ? madeUp : []

    onKeyChanged: {
        selected = 0;
        if (key === "") {
            shown = [];
            settledFor = "";
        } else if (ready && ready.text === key) {
            shown = ready.groups;
            settledFor = key;
        } else if (remembering && remembered[key] && settledFor !== key) {
            shown = remembered[key];
        } else if (runner.item && runner.item.text === key && settledFor !== key) {
            // The letter was not held back any longer. What has arrived so far is shown with it.
            shown = runner.item.groups.slice(0, 8);
        }
        ready = null;
    }

    // Results that come late can push others down. A highlight that was moved stays on its result, not on its place.
    // One that was not moved stays at the top.
    function show(groups) {
        const old = selected === 0 || selected < apps.length ? null : flat()[selected - apps.length] ?? null;
        shown = groups;
        if (old) {
            const at = flat().findIndex(item => item.part === old.part && item.title === old.title
                                                && item.subtext === old.subtext);
            selected = at < 0 ? 0 : apps.length + at;
        }
    }

    function same(a, b) {
        return a.length === b.length && a.every((group, i) => group.name === b[i].name
            && group.items.length === b[i].items.length && group.items.every((item, j) => {
                const other = b[i].items[j];
                return item.part === other.part && item.row === other.row && item.title === other.title && item.subtext === other.subtext;
            }));
    }
    onAskedChanged: {
        if (!view.primary) {
            return;
        }
        if (asked === "") {
            queryDelay.stop();
            if (runner.item) {
                runner.item.text = "";
            }
            return;
        }
        if (!queryDelay.running) {
            query();
        }
        if (asked !== key && remembering && remembered[asked]) {
            // Known from before: nothing to wait for.
            ov.answerReady();
        }
    }
    onRememberingChanged: {
        remembered = {};
        rememberedCount = 0;
    }

    // KDE's search has answered. The answer comes in pieces, so this is called when it says it is done, or a
    // moment after the first piece.
    function settled() {
        settle.stop();
        const text = runner.item ? runner.item.text : "";
        if (text === "" || text !== key && text !== asked) {
            return;
        }
        const groups = runner.item.groups.slice(0, 8);
        if (text === key) {
            // A remembered answer that turns out to be right stays as it is, which saves drawing it again.
            if (!same(shown, groups)) {
                show(groups);
            }
            settledFor = key;
        } else {
            ready = {text: text, groups: groups};
        }
        if (remembering) {
            if (!remembered[text]) {
                if (rememberedCount >= 200) {
                    remembered = {};
                    rememberedCount = 0;
                }
                rememberedCount++;
            }
            remembered[text] = groups;
        }
        if (text !== key) {
            ov.answerReady();
        }
    }
    readonly property int total: apps.length + groups.reduce((sum, group) => sum + group.items.length, 0)
    property int selected: 0
    readonly property bool inApps: selected < apps.length

    onTotalChanged: selected = Math.min(selected, Math.max(0, total - 1))

    // 0 = the group's name beside its results, as in GNOME. 1 = the name as a heading above them.
    readonly property bool headings: ov.configuration.SearchLayout === 1

    // KDE's search gives a group a name but no icon, so it is picked by the name. Others get a loupe.
    function groupIcon(name) {
        const key = name.toLowerCase();
        const known = [
            [/window/, "preferences-system-windows"], [/setting/, "systemsettings"],
            [/recent/, "document-open-recent"], [/file|folder|document|baloo/, "system-file-manager"],
            [/place|location/, "folder-favorites"], [/calcul|convert|unit/, "accessories-calculator"],
            [/bookmark/, "bookmarks"], [/web|browser|search/, "internet-web-browser"],
            [/power|session|shut|sleep/, "system-shutdown"], [/command|shell|terminal|konsole/, "utilities-terminal"],
            [/dictionar|spell/, "accessories-dictionary"], [/date|time|clock/, "clock"],
            [/software|discover|install/, "plasmadiscover"], [/activit/, "activities"], [/desktop/, "virtual-desktops"],
            [/contact|people/, "user-identity"], [/app/, "applications-all"], [/help|manual/, "help-browser"],
            [/kate|session/, "kate"], [/emoji|character/, "preferences-desktop-emoticons"],
        ];
        for (const [pattern, icon] of known) {
            if (pattern.test(key)) {
                return icon;
            }
        }
        return "search";
    }

    function flat() {
        let list = [];
        for (const group of groups) {
            list = list.concat(group.items);
        }
        return list;
    }

    function activate(newWindow) {
        if (selected < apps.length) {
            ov.openApp(apps[selected], newWindow);
        } else if (selected < total) {
            runItem(flat()[selected - apps.length]);
        }
    }

    function runItem(item) {
        // A remembered result cannot be opened before the new answer has confirmed it.
        if (answered && runner.item.run(item)) {
            ov.close();
        }
    }

    // Up and down skip over the row of apps, Tab goes one by one.
    function move(step, byRow) {
        let next = selected + step;
        if (byRow && inApps) {
            next = step > 0 ? apps.length : 0;
        } else if (byRow && next < apps.length) {
            next = 0;
        }
        selected = Math.max(0, Math.min(total - 1, next));
        Qt.callLater(showSelected);
    }

    function showSelected() {
        for (let i = 0; i < cards.count; i++) {
            const card = cards.itemAt(i);
            const row = card ? card.rowFor(selected) : null;
            if (row) {
                const y = row.mapToItem(column, 0, 0).y;
                list.contentY = Math.max(0, Math.min(Math.max(list.contentY, y + row.height + 24 - list.height), y - 24));
                return;
            }
        }
        list.contentY = 0;
    }

    // The first letter is searched for at once. While typing goes on, KDE's search is asked at most every 60 ms.
    Timer {
        id: queryDelay
        interval: 60
        onTriggered: root.query()
    }
    function query() {
        if (runner.item && runner.item.text !== asked) {
            settle.stop();
            runner.item.text = asked;
            queryDelay.restart();
        }
    }

    Connections {
        target: runner.item
        function onBusyChanged() {
            if (!runner.item.busy) {
                // The last piece is put in place after this.
                Qt.callLater(root.settled);
            }
        }
        function onGroupsChanged() {
            if (root.settledFor === root.key && runner.item.text === root.key) {
                // A late piece of an answer that is already on screen
                Qt.callLater(root.settled);
            } else if (!settle.running) {
                settle.start();
            }
        }
    }
    // Some parts of KDE's search take long. The answer is shown this long after its first piece at the latest.
    Timer {
        id: settle
        interval: 40
        onTriggered: root.settled()
    }
    Binding {
        target: runner.item
        when: runner.item !== null
        property: "wanted"
        value: ({
            windows: root.ov.configuration.SearchWindows,
            settings: root.ov.configuration.SearchSettings,
            files: root.ov.configuration.SearchFiles,
            calculator: root.ov.configuration.SearchCalculator,
            commands: root.ov.configuration.SearchCommands,
            other: root.ov.configuration.SearchOther,
        })
    }

    // Without a delay: a Timer would have the whole screen drawn once more when it runs out.
    Connections {
        target: root.ov
        function onVisibleChanged() {
            if (runner.item) {
                runner.item.ready = root.ov.visible;
            }
        }
    }

    // In its own file, so that app search keeps working if KDE changes this part.
    Loader {
        id: runner
        active: root.view.primary
        source: "Runner.qml"
    }

    Text {
        anchors.centerIn: parent
        visible: root.active && root.total === 0
        // Only changes while it can be seen, so that a letter that is held back causes no drawing.
        text: !root.active ? "" : root.answered ? "No results." : "Searching…"
        color: root.theme.fg
        font.pixelSize: 27
        font.bold: true
    }

    Flickable {
        id: list
        anchors.fill: parent
        contentHeight: column.height
        clip: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: column
            width: parent.width
            spacing: 16

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 30
                visible: root.apps.length > 0
                // The tiles always exist, so that typing only has to fill them.
                Repeater {
                    model: root.maxApps
                    AppTile {
                        required property int index
                        ov: root.ov
                        view: root.view
                        app: root.apps[index] ?? null
                        visible: app !== null
                        selected: root.selected === index
                        onClicked: newWindow => root.ov.openApp(app, newWindow)
                    }
                }
            }

            Repeater {
                id: cards
                // The cards and their rows always exist too.
                model: root.view.primary ? 8 : 0
                Item {
                    id: card
                    required property int index
                    readonly property var group: root.groups[index] ?? null
                    readonly property int count: group ? group.items.length : 0
                    visible: group !== null
                    readonly property real headingHeight: root.headings ? 34 : 0
                    readonly property int first: {
                        let start = root.apps.length;
                        for (let i = 0; i < index; i++) {
                            start += root.groups[i]?.items.length ?? 0;
                        }
                        return start;
                    }
                    function rowFor(at) {
                        return at >= first && at < first + count ? rows.itemAt(at - first) : null;
                    }
                    width: column.width
                    height: headingHeight + Math.max(root.headings ? 0 : 68, rowsColumn.height + 24)

                    Text {
                        visible: root.headings
                        x: 26
                        height: card.headingHeight - 6
                        verticalAlignment: Text.AlignBottom
                        textFormat: Text.PlainText
                        text: (card.group?.name ?? "")
                        color: root.theme.fg
                        font.pixelSize: root.theme.fontSize
                        font.bold: true
                    }

                    Rectangle {
                        y: card.headingHeight
                        width: parent.width
                        height: parent.height - y
                        radius: 24
                        color: root.theme.surface
                    }

                    Row {
                        visible: !root.headings
                        x: 24
                        y: 22
                        spacing: 12
                        Kirigami.Icon {
                            width: 24
                            height: 24
                            anchors.verticalCenter: parent.verticalCenter
                            source: root.active || root.priming ? root.groupIcon((card.group?.name ?? "")) : null
                        }
                        Text {
                            width: 130
                            height: 32
                            verticalAlignment: Text.AlignVCenter
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            text: (card.group?.name ?? "")
                            color: root.theme.fg
                            font.pixelSize: root.theme.fontSize
                        }
                    }

                    Column {
                        id: rowsColumn
                        x: root.headings ? 12 : 212
                        y: card.headingHeight + 12
                        width: parent.width - x - 12
                        Repeater {
                            id: rows
                            model: 5
                            Rectangle {
                                id: row
                                required property int index
                                readonly property var modelData: card.group?.items[index] ?? null
                                visible: modelData !== null
                                width: rowsColumn.width
                                height: 48
                                radius: 12
                                color: rowTap.pressed ? "#5a5a60"
                                     : root.selected === card.first + index || rowHover.hovered
                                       ? root.theme.surfaceActive : "transparent"
                                Kirigami.Icon {
                                    x: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 24
                                    height: 24
                                    source: root.active || root.priming ? row.modelData?.icon ?? null : null
                                }
                                Text {
                                    id: title
                                    x: 48
                                    width: Math.min(implicitWidth, row.width - 60)
                                    height: parent.height
                                    verticalAlignment: Text.AlignVCenter
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                    text: (row.modelData?.title ?? "").replace(/\s+/g, " ")
                                    color: root.theme.fg
                                    font.pixelSize: root.theme.fontSize
                                }
                                Text {
                                    anchors.left: title.right
                                    anchors.leftMargin: 12
                                    anchors.right: parent.right
                                    anchors.rightMargin: 12
                                    height: parent.height
                                    verticalAlignment: Text.AlignVCenter
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                    text: (row.modelData?.subtext ?? "").replace(/\s+/g, " ")
                                    color: root.theme.dim
                                    font.pixelSize: root.theme.fontSize
                                }
                                HoverHandler { id: rowHover }
                                TapHandler {
                                    id: rowTap
                                    onTapped: root.runItem(row.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
