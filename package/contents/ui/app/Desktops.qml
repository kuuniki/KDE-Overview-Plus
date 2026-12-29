// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.kwin as KWin

// KDE's virtual desktops, plus one empty workspace at the end like GNOME.
// The extra one becomes a real desktop only when it is used, and is removed again once it is empty.
QtObject {
    id: root

    required property var settings
    property bool wantExtra: true
    readonly property var list: KWin.Workspace.desktops
    readonly property int count: list.length + (showExtra ? 1 : 0)
    property bool showExtra: false

    // One row per workspace. Unlike a plain number, growing it leaves the existing items alone.
    readonly property ListModel rows: ListModel {}
    onCountChanged: syncRows()
    Component.onCompleted: syncRows()

    function syncRows() {
        while (rows.count < count) {
            rows.append({});
        }
        if (rows.count > count) {
            rows.remove(count, rows.count - count);
        }
    }

    function isEmpty(desktop) {
        for (const w of KWin.Workspace.stackingOrder) {
            if ((w.normalWindow || w.dialog) && !w.skipTaskbar && !w.onAllDesktops && w.desktops.includes(desktop)) {
                return false;
            }
        }
        return true;
    }

    function update() {
        showExtra = wantExtra && list.length > 0 && !isEmpty(list[list.length - 1]);
    }

    // The desktop at this position. Creates it if it is the extra one.
    function ensure(index) {
        if (index < list.length) {
            return list[index];
        }
        const before = KWin.Workspace.desktops.length;
        KWin.Workspace.createDesktop(list.length, "");
        if (KWin.Workspace.desktops.length === before) {
            // KWin allows only so many.
            return list[list.length - 1];
        }
        // The new desktop is the empty one at the end now.
        update();
        const desktop = KWin.Workspace.desktops[KWin.Workspace.desktops.length - 1];
        const own = settings.ownDesktops ? settings.ownDesktops.split(",") : [];
        settings.ownDesktops = own.concat(String(desktop.id)).join(",");
        return desktop;
    }

    function removeUnused() {
        let own = settings.ownDesktops ? settings.ownDesktops.split(",") : [];
        if (own.length === 0) {
            return;
        }
        for (const desktop of Array.from(KWin.Workspace.desktops)) {
            const id = String(desktop.id);
            if (own.includes(id) && KWin.Workspace.desktops.length > 1
                    && desktop !== KWin.Workspace.currentDesktop && isEmpty(desktop)) {
                own = own.filter(other => other !== id);
                KWin.Workspace.removeDesktop(desktop);
            }
        }
        settings.ownDesktops = own.join(",");
    }
}
