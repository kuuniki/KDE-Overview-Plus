// SPDX-License-Identifier: GPL-2.0-or-later
import QtCore
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.kwin as KWin

// The whole overview is built once, when KWin starts, and kept in memory without a window.
// Opening it only moves the finished items into the view KWin makes, so nothing has to load.
Parts {
    id: ov

    // The effect that KWin has loaded (main.qml)
    required property var host
    readonly property var configuration: host.configuration
    readonly property bool visible: host.visible

    // 0 = desktop, 1 = windows, 2 = app grid
    property real value: 0
    property int from: 0
    property int to: 0
    readonly property real progress: from === to ? 1 : Math.abs((value - from) / (to - from))
    readonly property bool moving: valueAnimation.running
    readonly property real iconVisibility: from === 1 || to === 1 ? 1 - Math.min(1, Math.abs(1 - value)) : 0

    // Off when animations are off in all of KDE
    readonly property bool animated: Kirigami.Units.longDuration > 0
    readonly property int duration: animated && configuration.Animate ? configuration.AnimationMs : 0
    readonly property int sideDuration: animated ? 250 : 0
    readonly property int shortDuration: Kirigami.Units.longDuration

    // The dock, the search field and sometimes a finished picture of the overview are kept ready, see Instant.qml.
    readonly property bool instant: configuration.InstantDock
    // This opening starts in its final state instead of animating towards it.
    property bool jump: false
    // The overview shows the picture that was kept ready instead of the live windows.
    property bool pictured: false
    // The kept picture is all that is drawn. The dock and the search field are part of it, so the first frame has
    // little to do. They are drawn for real a moment later, or as soon as the pointer moves or something is typed.
    property bool awake: false
    readonly property bool asleep: pictured && !awake && !searching
    // Until then, not even the hidden items are there, only the item with the picture (see ScreenView.qml). A window
    // that has changed since the picture was made needs them right away.
    property bool covering: false
    // At that moment the search page is drawn once, unseen, so that the graphics driver has set
    // up everything the page needs before the first letter is typed.
    property bool priming: false
    // The picture is being made: the overview is laid out in a window that is not on any screen.
    property bool posing: false
    readonly property bool starting: startTimer.running || retry.running
    // KWin has really started the overview. "visible" is only the wish for it.
    property bool running: false
    property int wanted: 1
    // There is a picture to open with
    readonly property bool pictureReady: wanted === 1 && quick.fresh && !quick.backgroundMarked
        && Object.values(views).every(view => view.hasPicture)

    // Without a graphics card an animation would only have a few steps and delay the result, so the overview opens and
    // closes in one step there.
    readonly property bool plain: quick.software
    property double startedAt: 0
    // How long this computer needed for the first picture the last time
    property double firstPicture: 0
    property bool timing: false

    property string searchText: ""
    // What has been typed. A letter is held back for a moment, until KDE's search has answered, so that all
    // results appear in one step. Until then this is ahead of searchText.
    property string askedText: ""
    signal answerReady()
    onSearchTextChanged: askedText = searchText
    // True while an app's right-click menu is open
    property bool menuOpen: false
    readonly property bool searching: searchText.trim().length > 0
    property var primaryView: null
    property var views: ({})

    // The window being dragged, and where the pointer is in global coordinates
    property var dragWindow: null
    property var dragApp: null
    property point dragPos: Qt.point(0, 0)

    readonly property var theme: QtObject {
        readonly property color base: "#222226"
        readonly property color fg: "#fafafb"
        readonly property color surface: "#38383b"
        readonly property color surfaceHover: "#48484c"
        readonly property color surfaceChecked: "#4b4b4f"
        readonly property color surfaceActive: "#4d4d51"
        readonly property color tileHover: "#323238"
        readonly property color tileActive: "#36363d"
        readonly property color entry: "#404045"
        readonly property color entryHover: "#4a4a50"
        readonly property color hint: Qt.rgba(0.98, 0.98, 0.984, 0.7)
        readonly property color dim: "#aeaeb1"
        readonly property color line: Qt.rgba(0.98, 0.98, 0.984, 0.1)
        readonly property color strip: "#47474f"
        readonly property color accent: Kirigami.Theme.highlightColor
        readonly property int fontSize: 15
    }

    readonly property KWin.WindowModel windowModel: KWin.WindowModel {}
    readonly property Apps apps: Apps { settings: ov.settings }
    readonly property Icons icons: Icons { ov: ov }
    readonly property Settings settings: Settings {
        id: settings
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/kde-overviewrc"
        property string pinned: "org.kde.dolphin.desktop,org.kde.konsole.desktop,systemsettings.desktop"
        property string ownDesktops: ""
    }
    readonly property Desktops desktops: Desktops {
        settings: ov.settings
        wantExtra: ov.configuration.ExtraWorkspace
    }

    // False when a transition was changed halfway and now passes through the state in between
    property bool direct: true

    // Interpolates between the three states the way the current transition runs.
    function mix(hidden, windows, grid) {
        const at = [hidden, windows, grid];
        if (!direct) {
            const low = Math.min(1, Math.floor(value));
            return at[low] + (at[low + 1] - at[low]) * (value - low);
        }
        return at[from] + (at[to] - at[from]) * progress;
    }

    function animateTo(target, curve) {
        valueAnimation.stop();
        waiting = [];
        waitTimer.stop();
        if (target !== 1) {
            pictured = false;
        }
        if (target === 0) {
            for (const name in views) {
                views[name].updatePanels();
            }
        }
        if (plain || jump || duration === 0) {
            direct = true;
            from = target;
            to = target;
            value = target;
            finished();
            return;
        }
        const start = value < 0.1 ? 0 : value;
        if (start === Math.round(start)) {
            direct = true;
            from = start;
        } else if (target === from) {
            from = to;
        } else {
            direct = false;
            from = value > target ? Math.ceil(value) : Math.floor(value);
        }
        to = target;
        if (value === target) {
            finished();
            return;
        }
        valueAnimation.from = value;
        valueAnimation.to = target;
        valueAnimation.duration = (value < 0.1 || target === 0) ? duration : sideDuration;
        valueAnimation.easing.type = curve;
        valueAnimation.start();
    }

    function finished() {
        if (to === 0) {
            pictured = false;
            quick.hide();
            host.visible = false;
            searchText = "";
            dragWindow = null;
            dragApp = null;
            desktops.removeUnused();
        }
    }

    function open(target) {
        if (starting) {
            wanted = target;
            return;
        }
        if (!visible) {
            // The dock goes first. Everything else is worked out while KWin shows it.
            wanted = target;
            choosePrimary();
            if (quick.show()) {
                startTimer.start();
                return;
            }
            start();
            return;
        }
        if (to !== target) {
            animateTo(target, Easing.OutQuad);
        }
    }

    function prepare(target) {
        searchText = "";
        value = duration > 0 && !plain && !jump ? 0 : target;
        startedAt = Date.now();
        timing = true;
        for (const name in views) {
            views[name].prepare();
        }
    }

    // KWin quietly refuses to start while another full-screen effect runs: KDE's own overview, or the slide between
    // two desktops. The picture must not stay on screen then. The slide is over soon, so it is tried again for a
    // moment; "retry" counts as starting.
    function appear() {
        host.visible = true;
        if (running) {
            retry.left = retry.most;
            return true;
        }
        quick.hide();
        host.visible = false;
        covering = false;
        pictured = false;
        priming = false;
        timing = false;
        jump = false;
        pose(0);
        if (retry.left > 0) {
            retry.left--;
            retry.start();
        } else {
            retry.left = retry.most;
        }
        return false;
    }

    function start() {
        pictured = pictureReady;
        awake = false;
        covering = pictured && Object.keys(quick.marked).length === 0;
        jump = pictured;
        prepare(wanted);
        if (!appear()) {
            return;
        }
        if (to !== wanted) {
            animateTo(wanted, Easing.OutQuad);
        }
        if (moving) {
            // The first frame takes the longest. The animation waits for it, or it would begin with a leap.
            waiting = Object.keys(views);
            valueAnimation.pause();
            waitTimer.interval = 250;
            waitTimer.restart();
        }
        jump = false;
    }

    // The screens that have not drawn their first frame yet
    property var waiting: []
    function drew(name) {
        waiting = waiting.filter(other => other !== name);
        if (waiting.length === 0) {
            waitTimer.interval = 1;
            waitTimer.restart();
        }
    }

    function backgroundOf(name) {
        const grab = quick.backgrounds[name];
        return grab ? grab.url : "";
    }

    function uncover() {
        if (!covering) {
            return;
        }
        covering = false;
        for (const name in views) {
            const view = views[name];
            if (view.cover.parent !== view) {
                view.parent = view.cover.parent;
                view.cover.parent = view;
            }
        }
        if (primaryView) {
            primaryView.takeFocus();
        }
    }
    onPicturedChanged: {
        if (!pictured) {
            uncover();
        }
    }

    function wake() {
        wakeTimer.stop();
        uncover();
        if (!awake) {
            awake = true;
            priming = to === 1 && !searching;
        }
    }

    // The window has changed since the picture was made, so it is shown live although the rest is a picture.
    function isPatched(window) {
        return pictured && quick.marked[String(window.internalId)] === true;
    }

    // Puts the overview in one of its states without showing it, for the picture that is kept ready.
    function pictureOf(name) {
        return quick.grabs[name] ?? "";
    }

    // After a search the kept picture is shown again if it is still right, which is much cheaper than having
    // KWin draw every window anew.
    onSearchingChanged: {
        if (!searching && (!quick.fresh || quick.backgroundMarked)) {
            pictured = false;
        }
    }

    onDragWindowChanged: {
        if (dragWindow) {
            pictured = false;
        }
    }

    function pose(state) {
        valueAnimation.stop();
        searchText = "";
        direct = true;
        from = state;
        to = state;
        value = state;
    }

    function close() {
        if (starting) {
            startTimer.stop();
            retry.stop();
            retry.left = retry.most;
            quick.hide();
            value = 0;
        } else if (visible && to !== 0) {
            searchText = "";
            animateTo(0, Easing.OutQuad);
        }
    }

    // Meta opens it, Meta again while it is still opening goes on to the apps, otherwise it closes.
    function toggle() {
        if (starting) {
            open(2);
        } else if (!visible || to === 0) {
            open(1);
        } else if (moving && to > from || to === 1 && Date.now() - startedAt < 300 + firstPicture) {
            // Without an opening animation, a second Meta within the time it would have taken counts the same.
            open(Math.min(2, to + 1));
        } else {
            close();
        }
    }

    function toggleApps() {
        if (visible && to === 2) {
            open(1);
        } else {
            searchText = "";
            open(2);
        }
    }

    function back() {
        if (searching) {
            searchText = "";
        } else if (to === 2) {
            open(1);
        } else {
            close();
        }
    }

    function activateWindow(window) {
        if (window.minimized) {
            window.minimized = false;
        }
        KWin.Workspace.activeWindow = window;
        close();
    }

    function openApp(app, newWindow) {
        const window = newWindow ? null : apps.recentWindow(app.id);
        if (window) {
            activateWindow(window);
        } else {
            apps.launch(app);
            close();
        }
    }

    function dropWindow(window, pos) {
        const screen = KWin.Workspace.screenAt(pos);
        const view = screen ? views[screen.name] : null;
        if (!view) {
            return;
        }
        if (window.output !== screen) {
            KWin.Workspace.sendClientToScreen(window, screen);
        }
        const index = view.workspaceAt(pos.x - screen.geometry.x, pos.y - screen.geometry.y);
        if (index >= 0) {
            const desktop = desktops.ensure(index);
            if (desktop && !window.onAllDesktops) {
                window.desktops = [desktop];
            }
        }
    }

    // Apps are compared by id, because lists hand out copies of them.
    function isDragged(app) {
        return dragApp !== null && app !== null && dragApp.id === app.id;
    }

    function dropApp(app, pos) {
        if (primaryView) {
            primaryView.dropApp(app);
        }
    }

    function toGlobal(item, pos) {
        const p = item.mapToItem(null, pos.x, pos.y);
        const holder = item.Window.window;
        return holder ? Qt.point(p.x + holder.x, p.y + holder.y) : p;
    }

    function showAppsClicked() {
        searchText = "";
        open(to === 2 ? 1 : 2);
    }

    function syncScreens() {
        const known = {};
        const screens = KWin.Workspace.screens;
        for (const screen of screens) {
            let view = views[screen.name];
            if (view && view.screen !== screen) {
                view.destroy();
                view = null;
            }
            known[screen.name] = view || screenComponent.createObject(shelf, {screen: screen, ov: ov});
        }
        for (const name in views) {
            if (!known[name]) {
                views[name].destroy();
            }
        }
        views = known;
        const before = primaryView;
        choosePrimary();
        if (running && primaryView && primaryView !== before) {
            primaryView.takeFocus();
        }
    }

    // The dock, the search field and the apps are on the screen with the pointer, or on the one with the active window if
    // that was chosen in the settings.
    function choosePrimary() {
        const screens = KWin.Workspace.screens;
        const wish = configuration.FollowMouse ? KWin.Workspace.screenAt(KWin.Workspace.cursorPos) : null;
        let chosen = wish ?? KWin.Workspace.activeScreen ?? screens[0];
        if (running && primaryView && screens.includes(primaryView.screen)) {
            chosen = primaryView.screen;
        }
        setPrimary(chosen ? views[chosen.name] ?? null : null);
    }

    function setPrimary(view) {
        const old = primaryView;
        for (const name in views) {
            views[name].primary = views[name] === view;
        }
        primaryView = view;
        if (view && old && old !== view && Object.values(views).includes(old)) {
            view.takeOver(old);
        }
    }

    // While the overview is open they move to the other screen together with the pointer, but not in the middle of
    // dragging something there.
    function follow() {
        const pos = KWin.Workspace.cursorPos;
        const now = primaryView?.screen.geometry;
        if (now && pos.x >= now.x && pos.x < now.x + now.width && pos.y >= now.y && pos.y < now.y + now.height) {
            return;
        }
        if (!running) {
            choosePrimary();
            return;
        }
        const screen = KWin.Workspace.screenAt(pos);
        const view = screen ? views[screen.name] ?? null : null;
        if (!view || view === primaryView || to === 0 || starting || dragWindow || dragApp) {
            return;
        }
        // Letters that are still held back go into the field first.
        primaryView?.entry.flush();
        pictured = false;
        setPrimary(view);
        const holder = host.viewForScreen(screen);
        if (holder) {
            host.activateView(holder);
        }
        view.takeFocus();
    }

    function attach(holder, screen) {
        if (!views[screen.name]) {
            // A screen that was plugged in while the overview is open
            syncScreens();
        }
        const view = views[screen.name];
        if (!view) {
            return;
        }
        (covering && view.hasPicture ? view.cover : view).parent = holder;
        if (view === primaryView) {
            view.takeFocus();
        }
    }

    function started() {
        running = true;
        if (primaryView) {
            const view = host.viewForScreen(primaryView.screen);
            if (view) {
                host.activateView(view);
            }
            primaryView.takeFocus();
        }
    }
    function stopped() {
        running = false;
        wakeTimer.stop();
        waitTimer.stop();
        waiting = [];
        priming = false;
        covering = false;
        // Take the items back before KWin throws the view away.
        for (const name in views) {
            views[name].parent = shelf;
            views[name].cover.parent = views[name];
        }
        value = 0;
        from = 0;
        to = 0;
        direct = true;
    }

    Component.onCompleted: syncScreens()

    Item {
        id: shelf
    }

    Component {
        id: screenComponent
        ScreenView {}
    }

    // In its own file, so that app search keeps working if KDE changes this part.
    readonly property var search: searchLoader.item
    Loader {
        id: searchLoader
        source: "Runner.qml"
    }
    Binding {
        target: ov.search
        when: ov.search !== null
        property: "wanted"
        value: ({
            windows: ov.configuration.SearchWindows,
            settings: ov.configuration.SearchSettings,
            files: ov.configuration.SearchFiles,
            calculator: ov.configuration.SearchCalculator,
            commands: ov.configuration.SearchCommands,
            other: ov.configuration.SearchOther,
        })
    }
    // Without a delay: a Timer would have the whole screen drawn once more when it runs out.
    onVisibleChanged: {
        if (search) {
            search.ready = visible;
        }
    }

    Instant {
        id: quick
        ov: ov
        shelf: shelf
        icon: warm.icon
    }

    Warm {
        id: warm
        ov: ov
        quick: quick
    }

    // The version from the KDE Store takes the Meta key by itself.
    Loader {
        active: ov.configuration.Store
        source: "Keys.qml"
    }

    // KWin gets this long to show the dock before the work of building the full picture begins.
    Timer {
        id: startTimer
        interval: 1
        onTriggered: ov.start()
    }
    Timer {
        id: wakeTimer
        interval: 250
        onTriggered: {
            if (ov.moving) {
                restart();
            } else if (ov.running) {
                ov.wake();
            }
        }
    }
    // Right after the last screen has drawn, or later for a screen that is switched off
    Timer {
        id: waitTimer
        onTriggered: {
            ov.waiting = [];
            valueAnimation.resume();
        }
    }
    Timer {
        id: retry
        readonly property int most: 8
        property int left: most
        interval: 60
        onTriggered: ov.start()
    }

    // Times the first picture of every opening.
    Connections {
        target: (ov.timing || ov.priming) && ov.primaryView ? ov.primaryView.cover.holderWindow : null
        function onAfterRendering() {
            ov.priming = false;
            if (!ov.timing) {
                return;
            }
            ov.timing = false;
            wakeTimer.start();
            ov.firstPicture = Date.now() - ov.startedAt;
        }
    }

    NumberAnimation {
        id: valueAnimation
        target: ov
        property: "value"
        onFinished: ov.finished()
    }

    Connections {
        target: KWin.Workspace
        function onScreensChanged() {
            Qt.callLater(ov.syncScreens);
        }
    }
    Connections {
        target: KWin.Workspace
        // Without a graphics card, the picture that is kept ready is of the screen that will be the primary one.
        enabled: ov.configuration.FollowMouse && (ov.running || ov.plain)
        function onCursorPosChanged() {
            ov.follow();
        }
    }
    Connections {
        target: KWin.Workspace
        // Mostly the screen is known before Meta is pressed, so that opening has less to do.
        function onWindowActivated() {
            if (!ov.visible && !ov.starting) {
                Qt.callLater(ov.choosePrimary);
            }
        }
    }

    KWin.ShortcutHandler {
        name: "KDE Overview"
        text: "Show or hide the Overview"
        sequence: "Meta"
        onActivated: ov.toggle()
    }

    KWin.ShortcutHandler {
        name: "KDE Overview Apps"
        text: "Show all apps in the Overview"
        sequence: "Meta+A"
        onActivated: ov.toggleApps()
    }

    KWin.ScreenEdgeHandler {
        enabled: ov.configuration.HotCorner
        edge: KWin.ScreenEdgeHandler.TopLeftEdge
        onActivated: ov.toggle()
    }
}
