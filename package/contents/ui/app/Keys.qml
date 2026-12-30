// SPDX-License-Identifier: GPL-2.0-or-later
import QtCore
import QtQuick
import org.kde.kwin as KWin

// Only used in the KDE Store version, which comes without the script that does this (take_keys in kde-overview).
//
// When two actions have the same key, KDE runs neither. So Meta is taken away from the application menu while the
// Overview is loaded and given back when it is unloaded: switched off in System Settings, or at logout. The next login
// takes it again. So nothing is left behind when somebody just removes the Overview.
//
// If the user picks another key for the Overview in System Settings, that stays, and Meta goes back to its old owner.
Parts {
    id: keys

    readonly property list<string> showId: ["kwin", "KDE Overview", "KWin", "Show or hide the Overview"]
    readonly property list<string> appsId: ["kwin", "KDE Overview Apps", "KWin", "Show all apps in the Overview"]
    readonly property list<int> showKey: [0x01000022]
    readonly property list<int> appsKey: [0x41 | 0x10000000]

    // Does the Overview have this key now, as far as known here?
    property bool showHeld: false
    property bool appsHeld: false
    // All keys the user has given the Overview for this, seen at the last check
    property var showOwn: []
    property var appsOwn: []

    Settings {
        id: store
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/kde-overviewrc"
        category: "Keys"
        // [{id, keys, key}]: whose key was taken, and all the keys that action had before
        property string taken: "[]"
        // The key was removed from the Overview by release(), not by the user.
        property bool showReturned: false
        property bool appsReturned: false
    }

    Component {
        id: caller
        KWin.DBusCall {
            service: "org.kde.kglobalaccel"
            path: "/kglobalaccel"
            dbusInterface: "org.kde.KGlobalAccel"
        }
    }

    // D-Bus only accepts lists with a type.
    Component {
        id: typed
        QtObject {
            property list<string> texts
            property list<int> numbers
        }
    }

    function ask(method, values, answer) {
        const call = caller.createObject(keys, {method: method, arguments: values});
        call.finished.connect(reply => {
            call.destroy();
            answer(reply[0]);
        });
        call.failed.connect(() => {
            console.warn("kde-overview: KDE's shortcuts did not answer " + method);
            call.destroy();
        });
        call.call();
    }

    // Without waiting for an answer, because this also runs while the Overview is being unloaded.
    function assign(id, numbers) {
        const lists = typed.createObject(null, {texts: id, numbers: numbers});
        caller.createObject(null, {method: "setForeignShortcut", arguments: [lists.texts, lists.numbers]}).call();
    }

    function check(name, id, key) {
        ask("shortcut", [id], own => {
            const numbers = Array.from(own ?? []);
            const has = numbers.includes(key[0]);
            keys[name + "Own"] = numbers;
            const returned = store[name + "Returned"];
            store[name + "Returned"] = false;
            if (has || returned) {
                take(name, id, key, has);
            } else if (keys[name + "Held"]) {
                // The user has just given the Overview another key, or none.
                keys[name + "Held"] = false;
                giveBack(key[0]);
            }
        });
    }

    function take(name, id, key, has) {
        ask("getGlobalShortcutsByKey", key, owners => {
            const taken = JSON.parse(store.taken);
            for (const [action, actionLabel, component, componentLabel, , , numbers] of owners ?? []) {
                if (component === id[0] && action === id[1]) {
                    continue;
                }
                const before = Array.from(numbers);
                if (!taken.some(one => one.key === key[0] && one.id[0] === component && one.id[1] === action)) {
                    taken.push({id: [component, action, componentLabel, actionLabel], keys: before, key: key[0]});
                }
                assign([component, action, componentLabel, actionLabel], before.filter(number => number !== key[0]));
            }
            store.taken = JSON.stringify(taken);
            if (!has) {
                keys[name + "Own"] = keys[name + "Own"].concat(key[0]);
                assign(id, keys[name + "Own"]);
            }
            keys[name + "Held"] = true;
        });
    }

    function giveBack(key) {
        const taken = JSON.parse(store.taken);
        for (const one of taken.filter(one => one.key === key)) {
            assign(one.id, one.keys);
        }
        store.taken = JSON.stringify(taken.filter(one => one.key !== key));
    }

    // A key that nobody else had stays.
    function release(name, id, key) {
        if (JSON.parse(store.taken).some(one => one.key === key)) {
            // First the Overview lets go: KDE does not give a key to an action while another one has it.
            assign(id, keys[name + "Own"].filter(number => number !== key));
            store[name + "Returned"] = true;
            giveBack(key);
        }
    }

    function checkAll() {
        check("show", showId, showKey);
        check("apps", appsId, appsKey);
    }

    // KDE does not tell when the user changes a shortcut. The first time is when the Overview has registered its own.
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            interval = 3000;
            keys.checkAll();
        }
    }

    Component.onDestruction: {
        if (showHeld) {
            release("show", showId, showKey[0]);
        }
        if (appsHeld) {
            release("apps", appsId, appsKey[0]);
        }
        store.sync();
    }
}
