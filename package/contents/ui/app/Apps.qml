// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.kwin as KWin
import org.kde.plasma.private.kicker as Kicker

// Installed apps from KDE's own menu, pinned apps and running apps.
QtObject {
    id: root

    required property var settings
    property var all: []
    property var byId: ({})
    property var running: []

    readonly property var pinnedIds: settings.pinned.split(",").filter(id => id.length > 0)
    readonly property var pinned: pinnedIds.map(id => byId[id]).filter(app => app)
    // The dash holds pinned apps, then running ones. The grid holds everything that is not pinned.
    readonly property var unpinnedRunning: running.filter(id => !pinnedIds.includes(id)).map(id => byId[id])
    readonly property var grid: all.filter(app => !pinnedIds.includes(app.id))

    function isPinned(id) {
        return pinnedIds.includes(id);
    }

    function pin(id, position) {
        const ids = pinnedIds.filter(other => other !== id);
        ids.splice(position === undefined ? ids.length : position, 0, id);
        settings.pinned = ids.join(",");
    }

    function unpin(id) {
        settings.pinned = pinnedIds.filter(other => other !== id).join(",");
    }

    function launch(app) {
        if (app.entry.source) {
            app.entry.source.trigger(app.entry.row, "", null);
        }
    }

    function launchAction(app, action) {
        app.entry.source.trigger(app.entry.row, action.actionId, action.actionArgument);
    }

    // Extra entries an app offers, such as "New Private Window"
    function actions(app) {
        const list = app.entry.actionList || [];
        return Array.from(list).filter(action => action.actionId === "_kicker_jumpListAction");
    }

    function idForWindow(window) {
        const names = [window.desktopFileName, window.resourceClass, window.resourceName];
        for (const name of names) {
            if (!name) {
                continue;
            }
            const id = lookup[String(name).toLowerCase()];
            if (id) {
                return id;
            }
        }
        return "";
    }

    function isAppWindow(window) {
        // KWin's own windows, such as the overview's dock, have no class.
        return window && window.managed && (window.normalWindow || window.dialog) && !window.skipTaskbar && !window.deleted
            && window.resourceClass !== "";
    }

    function windowsOf(id) {
        return Array.from(KWin.Workspace.stackingOrder)
            .filter(w => isAppWindow(w) && idForWindow(w) === id).reverse();
    }

    function recentWindow(id) {
        const windows = windowsOf(id);
        return windows.length > 0 ? windows[0] : null;
    }

    function search(text) {
        const terms = text.toLowerCase().split(/\s+/).filter(t => t);
        const found = [];
        for (const app of all) {
            let score = 0;
            for (const term of terms) {
                let s = 0;
                if (app.nameKey.startsWith(term)) {
                    s = 4;
                } else if (app.nameKey.includes(" " + term)) {
                    s = 3;
                } else if (app.nameKey.includes(term)) {
                    s = 2;
                } else if (app.extraKey.includes(term)) {
                    s = 1;
                }
                if (s === 0) {
                    score = 0;
                    break;
                }
                score += s;
            }
            if (score > 0) {
                found.push({app: app, score: score});
            }
        }
        found.sort((a, b) => b.score - a.score || a.app.nameKey.localeCompare(b.app.nameKey));
        return found.map(f => f.app);
    }

    property var lookup: ({})

    function rebuild() {
        const apps = [];
        const ids = {};
        const names = {};
        for (let i = 0; i < entries.count; i++) {
            const e = entries.objectAt(i);
            if (!e || !e.favoriteId) {
                continue;
            }
            const id = String(e.favoriteId).replace(/^applications:/, "");
            if (!id.endsWith(".desktop") || ids[id]) {
                continue;
            }
            const app = {
                id: id,
                name: e.name,
                icon: e.icon,
                nameKey: String(e.name).toLowerCase(),
                extraKey: (String(e.description || "") + " " + id).toLowerCase(),
                entry: e,
            };
            ids[id] = app;
            apps.push(app);
            const key = id.slice(0, -8).toLowerCase();
            names[key] = id;
            const last = key.split(".").pop();
            if (!names[last]) {
                names[last] = id;
            }
        }
        apps.sort((a, b) => a.name.localeCompare(b.name));
        lookup = names;
        byId = ids;
        all = apps;
        updateRunning();
    }

    function updateRunning() {
        const found = [];
        for (const w of KWin.Workspace.stackingOrder) {
            const id = isAppWindow(w) ? idForWindow(w) : "";
            if (id && !found.includes(id)) {
                found.push(id);
            }
        }
        // Keep the order apps were opened in, so icons do not jump around.
        const next = running.filter(id => found.includes(id)).concat(found.filter(id => !running.includes(id)));
        if (next.join() !== running.join()) {
            running = next;
        }
    }

    readonly property var rootModel: Kicker.RootModel {
        autoPopulate: false
        flat: true
        showAllApps: true
        showAllAppsCategorized: false
        showTopLevelItems: false
        showRecentApps: false
        showRecentDocs: false
        showPowerSession: false
        showFavoritesPlaceholder: false
        Component.onCompleted: refresh()
        onRefreshed: entries.model = modelForRow(0)
        onCountChanged: entries.model = modelForRow(0)
    }

    readonly property Instantiator entries: Instantiator {
        delegate: QtObject {
            required property int index
            required property var model
            readonly property int row: index
            readonly property var source: root.entries.model
            readonly property string name: model.display ?? ""
            readonly property var icon: model.decoration
            readonly property string favoriteId: model.favoriteId ?? ""
            readonly property string description: model.description ?? ""
            readonly property var actionList: model.actionList
        }
        onObjectAdded: Qt.callLater(root.rebuild)
        onObjectRemoved: Qt.callLater(root.rebuild)
    }

    readonly property Connections watcher: Connections {
        target: KWin.Workspace
        function onWindowAdded() {
            Qt.callLater(root.updateRunning);
        }
        function onWindowRemoved() {
            Qt.callLater(root.updateRunning);
        }
        function onWindowActivated() {
            Qt.callLater(root.updateRunning);
        }
    }
}
