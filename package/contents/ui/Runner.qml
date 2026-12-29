// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.milou as Milou

// Files, settings, calculator and the rest of KDE's own search.
//
// KDE's search asks all its parts at once and gives its answer when the slowest one is done. From the second letter
// on that is the software centre, which takes about 200 ms. So each part the overview shows is asked on its own here:
// the quick ones answer within a few milliseconds and are shown together, and only "everything else" is the whole
// of KDE's search, which comes when it comes.
QtObject {
    id: root

    property string text: ""
    // While the overview is open each part is kept prepared with a character that matches nothing, so that the
    // first letter is answered as fast as the next ones. (KDE's search lets go of everything when the text is empty.)
    property bool ready: false
    // The quick parts are still answering
    property bool busy: false
    // Which kinds of results are wanted, by the names in "kinds" below
    property var wanted: null
    // [{name, kind, items: [{part, row, title, subtext, icon}]}], always in the order of "kinds"
    property var groups: []

    // The kinds in the order their groups are shown in, each with the parts of KDE's search it is made of.
    // "other" has no parts of its own: it is all of KDE's search, without what the kinds before it show.
    readonly property var kinds: [
        ["windows", ["windows"]],
        ["settings", ["krunner_systemsettings"]],
        ["files", ["krunner_placesrunner", "locations", "krunner_recentdocuments", "baloosearch"]],
        ["calculator", ["calculator", "unitconverter", "krunner_converter"]],
        ["commands", ["krunner_sessions", "krunner_powerdevil"]],
        ["other", [""]],
    ]
    // Searching inside files can take long. Nothing waits for it: what it finds is put in when it comes.
    readonly property var slow: ["", "baloosearch"]
    readonly property var known: kinds.reduce((all, kind) => all.concat(kind[1].filter(id => id !== "")), [])
    // The parts that are asked. Only replaced when the list really differs, because every part is made anew then.
    property var asked: []
    onWantedChanged: {
        const list = [];
        // Not before the settings are known: a part that is made and at once let go of again can take KWin down.
        if (wanted) {
            kinds.forEach((kind, at) => {
                if (wanted[kind[0]] !== false) {
                    kind[1].forEach(id => list.push({kind: at, runner: id}));
                }
            });
        }
        if (JSON.stringify(list) !== JSON.stringify(asked)) {
            asked = list;
        }
    }

    // Every part starts all of KDE's search for itself, and the very first start writes the list of places if the
    // user has none yet. Two starts at once write it together, which takes KWin down. So one part starts alone,
    // with the places, and the others follow when it has answered.
    readonly property string places: "krunner_placesrunner"
    property bool alone: true
    property bool started: false
    readonly property ListModel list: ListModel {}
    onAskedChanged: {
        list.clear();
        asked.slice(0, started ? asked.length : 1).forEach(part => list.append(part));
        Qt.callLater(check);
    }
    function answered() {
        if (alone) {
            alone = false;
            // The first part lets go of its question before it gets its own runner.
            Qt.callLater(() => {
                started = true;
                asked.slice(1).forEach(part => list.append(part));
                Qt.callLater(check);
            });
        }
    }
    readonly property Timer patience: Timer {
        interval: 10000
        running: root.alone && root.asked.length > 0
        onTriggered: root.answered()
    }

    function run(item) {
        const part = parts.objectAt(item.part);
        return part ? part.results.run(part.results.index(item.row, 0)) : false;
    }

    // True for a result of the last part, all of KDE's search, that a kind before it is there for.
    // Files and folders of two parts carry their address instead of the name of their part.
    function covered(item) {
        return item.isApp || /^(file:|\/|~)/.test(item.match)
            || known.some(id => item.match === id || item.match.startsWith(id + "_"));
    }

    function rebuild() {
        const found = [];
        const byName = {};
        for (let p = 0; p < parts.count && text !== ""; p++) {
            const part = parts.objectAt(p);
            for (let i = 0; part && i < part.rows.count; i++) {
                const item = part.rows.objectAt(i);
                // A part asked alone gives only its own results. All of KDE's search gives everything, of which only
                // what nothing before shows is taken. (Apps are found by the overview itself.)
                if (!item || part.runner === "" && covered(item)) {
                    continue;
                }
                // The overview's own helper windows have no title.
                if (part.runner === "windows" && item.title === "") {
                    continue;
                }
                const name = part.kind + "/" + item.category;
                let group = byName[name];
                if (!group) {
                    group = byName[name] = {name: item.category, kind: part.kind, at: found.length, items: []};
                    found.push(group);
                }
                if (group.items.length < 5) {
                    group.items.push({part: p, row: item.index, title: item.title, subtext: item.subtext,
                                      icon: item.icon});
                }
            }
        }
        if (found.length > 0 || groups.length > 0) {
            groups = found.sort((a, b) => a.kind - b.kind || a.at - b.at);
        }
    }

    // Called when a part starts or stops answering, and when the text changes.
    function check() {
        let answering = asked.length > 0 && !started;
        for (let p = 0; p < parts.count; p++) {
            const part = parts.objectAt(p);
            answering = answering || part && !slow.includes(part.runner) && part.results.querying;
        }
        if (!answering) {
            // The groups are in place before anyone is told that the answer is there.
            rebuild();
        }
        busy = answering;
    }

    onTextChanged: {
        if (text !== "") {
            busy = true;
        }
        Qt.callLater(check);
    }

    readonly property Instantiator parts: Instantiator {
        model: root.list
        delegate: QtObject {
            id: part
            required property int kind
            required property string runner
            // Asked for a part that is not installed, KDE's search would ask all its parts instead.
            readonly property bool there: runner === results.singleRunner

            readonly property Milou.ResultsModel results: Milou.ResultsModel {
                limit: part.runner === "" ? 30 : 16
                singleRunner: root.started ? part.runner : root.places
                queryString: root.alone ? "\u200b" : !root.started || !part.there ? ""
                    : root.text !== "" ? root.text : root.ready ? "\u200b" : ""
                onQueryingChanged: {
                    if (!querying) {
                        root.answered();
                    }
                    Qt.callLater(root.check);
                }
                Component.onCompleted: {
                    // What was searched for is not written to KRunner's history on disk.
                    runnerManager.historyEnabled = false;
                    // Without the places there is nothing to wait for.
                    if (root.alone && singleRunner !== root.places) {
                        root.answered();
                    }
                }
            }

            readonly property Instantiator rows: Instantiator {
                model: part.results
                delegate: QtObject {
                    required property int index
                    required property var model
                    readonly property string title: model.display ?? ""
                    readonly property string subtext: model.subtext ?? ""
                    readonly property string category: model.category ?? ""
                    readonly property var icon: model.decoration
                    readonly property string match: model.matchId ?? ""
                    readonly property bool isApp: Array.from(model.urls ?? []).some(url => {
                        const s = String(url);
                        return s.startsWith("applications:") || s.endsWith(".desktop");
                    })
                    onTitleChanged: Qt.callLater(root.late)
                    onSubtextChanged: Qt.callLater(root.late)
                    onCategoryChanged: Qt.callLater(root.late)
                    onIndexChanged: Qt.callLater(root.late)
                }
                onObjectAdded: Qt.callLater(root.late)
                onObjectRemoved: Qt.callLater(root.late)
            }
        }
    }

    // Rows changed. While the quick parts are answering, their rows are taken together at the end.
    function late() {
        if (!busy) {
            rebuild();
        }
    }
}
