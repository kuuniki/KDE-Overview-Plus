// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.kwin as KWin
import "layout.js" as Layout

// Everything the overview shows on one screen. All sizes follow GNOME Shell 51.
FocusScope {
    id: root

    required property var ov
    required property var screen
    property bool primary: false
    // 1 on the primary screen, 0 on the others. In between while the dock and the search field move from one to another.
    property real lead: primary ? 1 : 0
    Behavior on lead {
        enabled: root.ov.running && !root.ov.plain && root.ov.duration > 0
        NumberAnimation {
            duration: root.ov.duration
            easing.type: Easing.OutQuad
        }
    }

    width: screen.geometry.width
    height: screen.geometry.height
    focus: true

    readonly property var theme: ov.theme
    // False while the picture that was kept ready stands in for the windows and the wallpaper
    // The windows are let go while search results cover them. A window picture that is asked for while it
    // cannot be seen stays empty.
    readonly property bool live: !ov.pictured && !(ov.searching && primary)
    readonly property real aspect: width / height

    // A KDE panel at the top stays visible, like GNOME's top bar.
    property real inset: 0
    readonly property real topInset: lead > 0 ? inset : 0
    property bool panel: false
    property var panels: ({})
    readonly property real space: height - topInset
    readonly property int spacing: Math.round(space * 0.02)
    readonly property real searchHeight: 55
    readonly property real dashHeight: dash.implicitHeight
    readonly property bool stripShown: lead > 0 && ov.desktops.count > 2
    readonly property real stripHeight: ov.desktops.count > 2 ? Math.min(Math.round(space * 0.05), 400) : 0

    // Where the dock and the search field rest, for the copies that appear before everything else
    readonly property rect dashRect: Qt.rect(dash.x, height - dash.height, dash.width, dash.height)
    readonly property rect entryRect: Qt.rect(entry.x, entry.y, entry.width, entry.height)
    readonly property real dashMaxWidth: dash.maxWidth
    readonly property real dashMaxHeight: dash.maxHeight

    readonly property var hiddenBox: ({x: 0, y: 0, width: width, height: height})
    readonly property var windowsBox: {
        const pad = Math.round(0.2 * height / 2);
        return between({x: 0, y: pad, width: width, height: height - 2 * pad}, mainBox, lead);
    }
    // The same on the primary screen
    readonly property var mainBox: {
        const top = searchHeight + Math.round(spacing * 0.6) + (stripHeight > 0 ? stripHeight + Math.round(spacing * 0.4) : 0);
        return {x: 0, y: topInset + top, width: width, height: space - dashHeight - spacing - top};
    }
    readonly property var gridBox: between(windowsBox,
        {x: 0, y: topInset + searchHeight + spacing, width: width, height: Math.round(space * 0.15)}, lead)

    function between(a, b, amount) {
        return amount === 0 ? a : amount === 1 ? b : {
            x: Layout.lerp(a.x, b.x, amount), y: Layout.lerp(a.y, b.y, amount),
            width: Layout.lerp(a.width, b.width, amount), height: Layout.lerp(a.height, b.height, amount),
        };
    }

    // 0 = one workspace fills the box, 1 = all workspaces side by side
    readonly property real fit: lead * ov.mix(0, 0, 1)
    // How far the windows are spread out
    readonly property real spread: Layout.lerp(ov.mix(0, 1, 1), ov.mix(0, 1, 0), lead)

    readonly property var currentDesktop: KWin.Workspace.currentDesktopForScreen
        ? (desktopTick, KWin.Workspace.currentDesktopForScreen(screen)) : KWin.Workspace.currentDesktop
    property int desktopTick: 0
    readonly property int currentIndex: Math.max(0, ov.desktops.list.indexOf(currentDesktop))
    property real scroll: currentIndex
    Behavior on scroll {
        enabled: root.ov.visible
        NumberAnimation {
            duration: root.ov.sideDuration
            easing.type: Easing.OutCubic
        }
    }

    // KDE draws the wallpaper in a window. It can appear, or be replaced, long after KWin started.
    property var wallpaperWindow: null

    function updateWallpaper() {
        let found = null;
        for (const w of KWin.Workspace.stackingOrder) {
            if (w.desktopWindow && !w.deleted && w.output === screen
                    && (w.activities.length === 0 || w.activities.includes(KWin.Workspace.currentActivity))
                    && (!found || w.width === width && w.height === height)) {
                found = w;
            }
        }
        wallpaperWindow = found;
    }

    // KWin clears its view before each frame. In the right colour that is the background already, without a
    // rectangle as large as the screen on top. The window the picture is taken in keeps its own rectangle.
    readonly property bool cleared: ov.visible && !ov.posing
    onClearedChanged: tint()
    function tint() {
        if (cleared && cover.holderWindow) {
            cover.holderWindow.color = theme.base;
        }
    }
    Component.onCompleted: updateWallpaper()

    // Keyboard selection
    property var selectedWindow: null
    property int selectedApp: -1

    // "offset" says how many workspaces away from the current one.
    function singleCard(box, offset) {
        const cardWidth = box.height * aspect;
        const gap = Layout.clamp((box.width - cardWidth) / 2 - cardWidth * 0.4, 24, 80);
        return {x: box.x + (box.width - cardWidth) / 2 + offset * (cardWidth + gap), y: box.y,
                width: cardWidth, height: box.height};
    }

    function gridCard(box, index) {
        const count = ov.desktops.count;
        const free = box.width - 24 * (count + 1);
        let cardWidth = free / count;
        let x = 24;
        if (cardWidth / aspect > box.height) {
            cardWidth = box.height * aspect;
            x += Math.max((free - cardWidth * count) / 2, 0);
        }
        const cardHeight = cardWidth / aspect;
        return {x: box.x + x + index * (cardWidth + 24), y: box.y + (box.height - cardHeight) / 2,
                width: cardWidth, height: cardHeight};
    }

    readonly property var box: ({
        x: 0,
        y: ov.mix(hiddenBox.y, windowsBox.y, gridBox.y),
        width: width,
        height: ov.mix(hiddenBox.height, windowsBox.height, gridBox.height),
    })
    // The windows are laid out for the size a workspace has on the primary screen. On the others it is only scaled, so
    // nothing has to be laid out again when the primary screen changes.
    readonly property real cardWidthForWindows: mainBox.height * aspect
    readonly property real cardHeightForWindows: mainBox.height

    function prepare() {
        selectedWindow = null;
        selectedApp = -1;
        ov.desktops.update();
        updateInset();
        updatePanels();
        updateWallpaper();
        appGrid.page = 0;
        for (let i = 0; i < cards.count; i++) {
            cards.itemAt(i).relayout();
        }
    }

    // The panels of KDE on this screen that can be seen on the desktop: not those that are hidden, or behind a window, such
    // as one in full screen.
    function visiblePanels() {
        const found = {};
        const windows = KWin.Workspace.stackingOrder;
        for (let i = 0; i < windows.length; i++) {
            const panel = windows[i];
            if (panel.dock && !panel.hidden && panel.output === screen
                    && !windows.slice(i + 1).some(w => covers(w, panel))) {
                found[String(panel.internalId)] = true;
            }
        }
        return found;
    }

    function covers(window, panel) {
        return (window.normalWindow || window.dialog || window.fullScreen) && !window.minimized && !window.hidden
            && (window.desktops.length === 0 || window.desktops.includes(currentDesktop))
            && (window.activities.length === 0 || window.activities.includes(KWin.Workspace.currentActivity))
            && window.x < panel.x + panel.width && window.x + window.width > panel.x
            && window.y < panel.y + panel.height && window.y + window.height > panel.y;
    }

    // One that is not at the top
    function hasPanel() {
        const visible = visiblePanels();
        return KWin.Workspace.stackingOrder.some(w => visible[String(w.internalId)] && w.y - screen.geometry.y >= topInset);
    }

    // Before opening, and again before closing, because the windows can have changed in between
    function updatePanels() {
        panels = visiblePanels();
        panel = hasPanel();
    }

    function updateInset() {
        let found = 0;
        for (const w of KWin.Workspace.stackingOrder) {
            if (w.dock && !w.hidden && w.output === screen && w.width > w.height
                    && w.y - screen.geometry.y < 20 && w.height < height / 5) {
                found = Math.max(found, w.y - screen.geometry.y + w.height);
            }
        }
        inset = found;
    }

    function grabWallpaper(done) {
        const card = cards.itemAt(Math.min(currentIndex, cards.count - 1));
        if (card && wallpaperWindow) {
            card.wallpaper.grabToImage(done, Qt.size(Math.round(card.width / 4), Math.round(card.height / 4)));
        }
    }

    function takeFocus() {
        (ov.covering ? cover : entry).forceActiveFocus();
    }

    // The other screen was the primary one until now. What was typed there and what was found stays.
    function takeOver(old) {
        results.adopt(old.results);
        entry.moveCursor(old.entry.cursor);
        appGrid.go(Math.floor(old.appGrid.page * old.appGrid.perPage / appGrid.perPage));
        selectedApp = old.selectedApp;
        linger.stop();
        old.leave();
    }
    function leave() {
        // Its picture shows the workspaces in another place.
        linger.stop();
        menu.close();
        selectedWindow = null;
        selectedApp = -1;
    }

    // A click that came before the item under the pointer was there to receive it
    function clickAt(x, y) {
        let item = root;
        let target = null;
        while (item) {
            item = Array.from(item.children).reverse().find(child => child !== cover && child.visible
                && child.contains(root.mapToItem(child, x, y)));
            if (item && typeof item.choose === "function") {
                target = item;
            }
        }
        if (target) {
            target.choose();
        } else if (y > entryRect.y + entryRect.height && y < dashRect.y) {
            ov.close();
        }
    }

    // Index of the workspace at this point of the screen, or -1
    function workspaceAt(x, y) {
        if (!primary) {
            return ov.desktops.list.length > 0 ? currentIndex : -1;
        }
        if (stripShown) {
            const index = strip.indexAt(x - strip.x, y - strip.y);
            if (index >= 0) {
                return index;
            }
        }
        for (let i = 0; i < cards.count; i++) {
            const card = cards.itemAt(i);
            const p = card.mapFromItem(root, x, y);
            if (card.contains(p)) {
                return i;
            }
        }
        return -1;
    }

    function goToDesktop(index) {
        if (index < 0 || index >= ov.desktops.count) {
            return;
        }
        const desktop = ov.desktops.ensure(index);
        if (KWin.Workspace.setCurrentDesktopForScreen) {
            KWin.Workspace.setCurrentDesktopForScreen(desktop, screen);
        } else {
            KWin.Workspace.currentDesktop = desktop;
        }
    }

    function clickDesktop(index) {
        const leave = index === currentIndex || ov.to === 2;
        goToDesktop(index);
        if (leave) {
            ov.close();
        }
    }

    // Arrow keys: jump to the nearest window in that direction.
    function moveWindow(dx, dy) {
        const card = cards.itemAt(currentIndex);
        const list = card ? card.windowItems() : [];
        if (list.length === 0) {
            return;
        }
        const now = list.find(item => item.window === selectedWindow);
        if (!now) {
            selectedWindow = list[dx < 0 || dy < 0 ? list.length - 1 : 0].window;
            return;
        }
        let best = null;
        let bestScore = Infinity;
        for (const item of list) {
            const x = (item.slotCenter.x - now.slotCenter.x);
            const y = (item.slotCenter.y - now.slotCenter.y);
            const ahead = x * dx + y * dy;
            const aside = Math.abs(x * dy) + Math.abs(y * dx);
            if (item !== now && ahead > 1 && ahead + aside * 2 < bestScore) {
                best = item;
                bestScore = ahead + aside * 2;
            }
        }
        if (best) {
            selectedWindow = best.window;
        }
    }

    function stepWindow(step) {
        const card = cards.itemAt(currentIndex);
        const list = card ? card.windowItems() : [];
        if (list.length > 0) {
            const at = list.findIndex(item => item.window === selectedWindow);
            selectedWindow = list[at < 0 ? (step > 0 ? 0 : list.length - 1) : (at + step + list.length) % list.length].window;
        }
    }

    function handleKey(event) {
        const key = event.key;
        const dx = key === Qt.Key_Right ? 1 : key === Qt.Key_Left ? -1 : 0;
        const dy = key === Qt.Key_Down ? 1 : key === Qt.Key_Up ? -1 : 0;
        const step = key === Qt.Key_Tab ? 1 : key === Qt.Key_Backtab ? -1 : 0;
        const page = key === Qt.Key_PageDown ? 1 : key === Qt.Key_PageUp ? -1 : 0;
        const enter = key === Qt.Key_Return || key === Qt.Key_Enter;
        event.accepted = true;

        if (menu.visible && key === Qt.Key_Escape) {
            menu.close();
        } else if (key === Qt.Key_Escape) {
            ov.back();
        } else if (ov.searching) {
            if (enter) {
                results.activate(event.modifiers & Qt.ControlModifier);
            } else if (dy !== 0 || step !== 0) {
                results.move(dy || step, dy !== 0);
            } else if (dx !== 0 && results.inApps && (dx < 0 ? results.selected > 0 : entry.atEnd)) {
                results.move(dx, false);
            } else {
                event.accepted = false;
            }
        } else if (ov.to === 2) {
            if (enter && selectedApp >= 0) {
                ov.openApp(ov.apps.grid[selectedApp], event.modifiers & Qt.ControlModifier);
            } else if (page !== 0) {
                appGrid.go(appGrid.page + page);
            } else if (dx !== 0 || dy !== 0 || step !== 0) {
                const last = ov.apps.grid.length - 1;
                const next = selectedApp < 0 ? appGrid.page * appGrid.perPage
                                             : selectedApp + dx + step + dy * appGrid.columns;
                if (next >= 0 && next <= last) {
                    selectedApp = next;
                    appGrid.go(Math.floor(next / appGrid.perPage));
                }
            } else {
                event.accepted = enter;
            }
        } else {
            if (enter) {
                if (selectedWindow) {
                    ov.activateWindow(selectedWindow);
                } else {
                    ov.close();
                }
            } else if (page !== 0) {
                goToDesktop(currentIndex + page);
            } else if (step !== 0) {
                ov.pictured = false;
                stepWindow(step);
            } else if (dx !== 0 || dy !== 0) {
                ov.pictured = false;
                moveWindow(dx, dy);
            } else {
                event.accepted = false;
            }
        }
    }

    Connections {
        target: KWin.Workspace
        function onWindowAdded(window) {
            if (window.desktopWindow) {
                Qt.callLater(root.updateWallpaper);
            }
        }
        function onWindowRemoved(window) {
            if (window === root.wallpaperWindow) {
                root.wallpaperWindow = null;
                Qt.callLater(root.updateWallpaper);
            }
        }
        function onCurrentDesktopChanged() {
            root.desktopTick++;
            // The workspaces slide, so the picture of how they were must not stay behind them.
            linger.stop();
            root.selectedWindow = null;
        }
    }

    Connections {
        target: root.ov
        function onSearchTextChanged() {
            if (entry.text !== root.ov.searchText) {
                entry.text = root.ov.searchText;
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: root.theme.base
        visible: !picture.visible && !root.cleared
    }

    // The picture that was kept ready: the workspaces with their windows, as they look when the overview is open.
    // It stays for a moment after the live windows have taken over, so that no frame is without them.
    readonly property bool hasPicture: pictureData.status === Image.Ready
    readonly property alias cover: cover
    // With its picture, the overview opens as this item alone. The rest, which is a lot more to set up, joins it a
    // moment later, or at the first sign of the pointer or the keyboard (see main.qml).
    Item {
        id: cover
        readonly property var holderWindow: Window.window
        width: root.width
        height: root.height
        z: -1
        onHolderWindowChanged: root.tint()
        Keys.onPressed: event => {
            if (root.ov.covering) {
                root.ov.wake();
                entry.press(event);
            }
        }

        Image {
            id: pictureData
            anchors.fill: parent
            cache: false
            // Only used if the shader below does not work on this graphics card
            visible: picture.visible && picture.status === ShaderEffect.Error
            // Always loaded, so that opening does not have to wait for it
            source: root.ov.pictureOf(root.screen.name)
        }
        // Drawn without blending: the picture has no holes, and plain copying is the cheapest way to fill a screen.
        ShaderEffect {
            id: picture
            anchors.fill: parent
            visible: (root.ov.pictured || linger.running) && !(root.ov.searching && root.primary)
            blending: false
            property var source: pictureData
            fragmentShader: Qt.resolvedUrl("shaders/opaque.frag.qsb")
        }

        MouseArea {
            property point first: Qt.point(-1, -1)
            anchors.fill: parent
            enabled: root.ov.covering || pressed
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            onEnabledChanged: first = Qt.point(-1, -1)
            onPositionChanged: mouse => {
                if (first.x < 0) {
                    first = Qt.point(mouse.x, mouse.y);
                } else if (mouse.x !== first.x || mouse.y !== first.y) {
                    root.ov.wake();
                }
            }
            onWheel: root.ov.wake()
            onPressed: root.ov.wake()
            onClicked: mouse => {
                if (mouse.button === Qt.LeftButton) {
                    root.clickAt(mouse.x, mouse.y);
                }
            }
        }
    }
    Timer {
        id: linger
        interval: 150
    }
    Connections {
        target: root.ov.waiting.length > 0 ? root.cover.holderWindow : null
        function onAfterRendering() {
            root.ov.drew(root.screen.name);
        }
    }
    Connections {
        target: root.ov
        function onPicturedChanged() {
            if (!root.ov.pictured && root.ov.visible && root.ov.to === 1) {
                linger.restart();
            }
        }
    }
    // Moving the pointer over the workspaces brings the live windows, which can be highlighted.
    HoverHandler {
        enabled: root.ov.pictured
        property point first: Qt.point(-1, -1)
        onEnabledChanged: first = Qt.point(-1, -1)
        onPointChanged: {
            const p = point.position;
            if (first.x < 0) {
                first = p;
                return;
            }
            root.ov.wake();
            if (Math.abs(p.x - first.x) + Math.abs(p.y - first.y) > 3 && p.y > root.entryRect.y + root.entryRect.height
                    && p.y < root.dashRect.y) {
                root.ov.pictured = false;
            }
        }
    }

    // Clicking the empty area closes the overview, scrolling changes workspace or page.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: {
            if (menu.visible) {
                menu.close();
            } else if (root.ov.searching) {
                root.ov.searchText = "";
            } else {
                root.ov.close();
            }
        }
        property real wheelSum: 0
        onWheel: wheel => {
            if (!root.primary || root.ov.searching || wheelPause.running) {
                return;
            }
            wheelSum += wheel.angleDelta.y || wheel.angleDelta.x;
            if (Math.abs(wheelSum) >= 120) {
                const step = wheelSum < 0 ? 1 : -1;
                wheelSum = 0;
                wheelPause.start();
                if (root.ov.to === 2) {
                    appGrid.go(appGrid.page + step);
                } else {
                    root.goToDesktop(root.currentIndex + step);
                }
            }
        }
        Timer {
            id: wheelPause
            interval: 150
        }
    }

    Item {
        id: workspaces
        anchors.fill: parent
        // Search results replace the workspaces at once: a typed letter shows its results in the next frame.
        visible: !(root.ov.searching && root.primary)

        Repeater {
            id: cards
            model: root.ov.desktops.rows
            WorkspaceCard {
                required property int index
                readonly property var single: root.singleCard(root.box, root.lead > 0 ? index - root.scroll : 0)
                readonly property var small: root.fit > 0 ? root.gridCard(root.gridBox, index) : single

                ov: root.ov
                view: root
                desktop: root.ov.desktops.list[index] ?? null
                current: index === root.currentIndex
                x: Layout.lerp(single.x, small.x, root.fit)
                y: Layout.lerp(single.y, small.y, root.fit)
                width: Layout.lerp(single.width, small.width, root.fit)
                height: Layout.lerp(single.height, small.height, root.fit)
                scale: Layout.lerp(1, 0.94, Math.min(1, Math.abs(root.scroll - index)) * root.lead)
                // The other screens only show the current workspace.
                opacity: current ? 1 : root.lead
                visible: opacity > 0 && x < root.width && x + width > 0
                onClicked: root.clickDesktop(index)
            }
        }
    }

    WorkspaceStrip {
        id: strip
        ov: root.ov
        view: root
        visible: root.stripShown && opacity > 0
        opacity: root.ov.searching || root.ov.pictured ? 0 : root.lead * root.ov.mix(0, 1, 0)
        scale: root.ov.mix(1, 1, 0.5)
        x: (root.width - width) / 2
        y: root.topInset + root.searchHeight + Math.round(root.spacing * 0.6)
        height: root.stripHeight
    }

    AppGrid {
        id: appGrid
        readonly property real shownY: root.gridBox.y + root.gridBox.height + root.spacing
        ov: root.ov
        view: root
        width: root.width
        height: root.space - root.searchHeight - root.gridBox.height - root.dashHeight - 3 * root.spacing
        y: Layout.lerp(root.height, root.ov.mix(root.height, root.height, shownY), root.lead)
        visible: root.lead > 0 && (root.ov.from === 2 || root.ov.to === 2) && !root.ov.searching
    }

    readonly property alias results: results
    readonly property alias entry: entry
    readonly property alias appGrid: appGrid

    SearchResults {
        id: results
        ov: root.ov
        view: root
        active: root.primary && root.ov.searching
        priming: root.primary && root.ov.priming && !root.ov.searching
        // Behind everything, and as good as see-through, while it is only drawn for the graphics driver's sake
        z: priming ? -2 : 0
        x: (root.width - width) / 2
        y: root.topInset + root.searchHeight + root.spacing
        width: Math.min(1044, root.width - 48)
        height: root.space - root.searchHeight - root.dashHeight - 2 * root.spacing
        opacity: priming ? 0.002 : active ? root.ov.mix(0, 1, 1) : 0
        visible: opacity > 0
    }

    // KDE's own panels, except one at the top, are gone with the first frame and back as soon as closing starts. So they
    // are never next to the dock, which does the opposite.
    Repeater {
        model: KWin.WindowFilterModel {
            windowModel: root.ov.windowModel
            screenName: root.screen.name
            windowType: KWin.WindowFilterModel.Dock
            minimizedWindows: true
        }
        KWin.WindowThumbnail {
            required property var window
            readonly property bool stays: root.topInset > 0 && window.y - root.screen.geometry.y < root.topInset
                && window.width > window.height
            client: root.live || stays && root.ov.isPatched(window) ? window : null
            x: window.x - root.screen.geometry.x
            y: window.y - root.screen.geometry.y
            width: window.width
            height: window.height
            opacity: stays ? root.lead : 1
            visible: !window.hidden && (stays || root.ov.to === 0 && root.panels[String(window.internalId)] === true)
        }
    }

    SearchEntry {
        id: entry
        ov: root.ov
        visible: root.lead > 0
        opacity: root.ov.asleep ? 0 : root.lead * (root.ov.instant && root.ov.to !== 0 ? 1 : root.ov.mix(0, 1, 1))
        still: root.ov.posing
        x: Math.round((root.width - width) / 2)
        y: root.topInset + 12
        onKey: event => root.handleKey(event)
    }

    Dash {
        id: dash
        ov: root.ov
        view: root
        visible: root.lead > 0
        maxWidth: root.width - 12
        maxHeight: Math.round(root.space * 0.16)
        x: Math.round((root.width - width) / 2)
        y: root.height - height * root.lead * (root.ov.instant && root.ov.to !== 0 ? 1 : root.ov.mix(0, 1, 1))
        opacity: root.ov.asleep || root.panel && root.ov.to === 0 ? 0
            : root.ov.instant ? 1 : root.ov.mix(0, 1, 1)
    }

    AppMenu {
        id: menu
        ov: root.ov
        width: root.width
        height: root.height
    }

    function showMenu(app, item, above) {
        menu.show(app, item, above);
    }

    function dropApp(app) {
        dash.drop(app);
    }

    // The app being dragged
    Kirigami.Icon {
        width: 64
        height: 64
        roundToIconSize: false
        source: root.ov.dragApp ? root.ov.dragApp.icon : null
        visible: root.ov.dragApp !== null
        x: root.ov.dragPos.x - root.screen.geometry.x - 32
        y: root.ov.dragPos.y - root.screen.geometry.y - 32
    }

    // The window being dragged
    KWin.WindowThumbnail {
        id: ghost
        readonly property var window: root.ov.dragWindow
        readonly property real localX: root.ov.dragPos.x - root.screen.geometry.x
        readonly property real localY: root.ov.dragPos.y - root.screen.geometry.y
        readonly property real factor: window ? Math.min(1, 256 / Math.max(window.width, window.height)) : 1
        client: window
        width: window ? window.width * factor : 0
        height: window ? window.height * factor : 0
        x: localX - width / 2
        y: localY - height / 2
        opacity: 0.6
        visible: window !== null && localX >= 0 && localX < root.width && localY >= 0 && localY < root.height
    }
}
