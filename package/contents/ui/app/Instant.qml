// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.kwin as KWin
import org.kde.kirigami as Kirigami

// What is kept ready for the moment Meta is released, on a computer without a graphics card.
//
// The dock and the search field wait in small windows of their own, far outside the screens. On Meta they are only moved
// into place, which needs no drawing, so they are on screen with the next frame.
//
// A finished picture of each screen's overview is kept as well. The overview opens as that picture, in one single frame,
// with the windows on top that have changed since it was made. Everything else follows a moment later, or as soon as the
// pointer moves or something is typed. The picture is made again, out of sight, whenever the windows or workspaces have
// changed.
//
// A graphics card draws the live overview about as fast. There it opens live from the first frame, because changing from
// a picture to the real windows can be seen.
Item {
    id: root

    required property var ov
    required property Item shelf

    readonly property int flags: Qt.FramelessWindowHint | Qt.BypassWindowManagerHint | Qt.WindowDoesNotAcceptFocus
        | Qt.WindowTransparentForInput | Qt.WindowStaysOnTopHint
    readonly property var view: ov.primaryView
    // An icon that is loaded ahead: {source, pixels, key}
    property var icon: null
    // Its picture is being taken. Until then the next one has to wait.
    property bool taking: false
    property bool shown: false
    // KWin draws with the processor.
    readonly property bool software: /OpenGL renderer string:.*(llvmpipe|softpipe|swrast)/.test(KWin.Workspace.supportInformation())
    // KWin has finished starting
    property bool ready: false
    // The picture shows the windows where they are now
    property bool fresh: false
    // A window has drawn something new since the picture was made
    property bool stale: false
    // Which ones, by id. These are shown live on top of the picture.
    property var marked: ({})
    // The wallpaper is one of them. Then there is no use for the picture.
    property bool backgroundMarked: false
    signal renewed()
    // Listening for windows that draw something new
    property bool watching: false
    // The addresses of the finished pictures, by screen name
    property var grabs: ({})
    // Small pictures of the wallpapers, by screen name
    property var backgrounds: ({})
    property var pending: ({})
    property var pendingBackgrounds: ({})
    // The picture is being drawn
    property bool busy: false
    property bool again: false
    property int step: 0
    // In which step KWin made the pictures of the windows that the picture consists of, or -1
    property int filledAt: -1
    // The picture was drawn since then
    property bool drawn: false
    property int grabbedAt: 0
    property double began: 0
    // Drawing the picture takes long on this computer, so it waits for a quiet moment.
    property bool slow: false
    property var pictures: ({})

    // Shows the dock and the search field. False if they are not ready or not needed.
    function show() {
        if (busy) {
            release();
            again = true;
            settle.restart();
        }
        if (!ready || !ov.instant || !view) {
            return false;
        }
        // With a graphics card everything is there just as soon. And they must not lie on top of a panel of KDE.
        if (!software || view.hasPanel()) {
            return false;
        }
        if (ov.pictureReady) {
            // The picture has them already.
            return false;
        }
        shown = true;
        return true;
    }

    // A window has drawn something new. This is asked for once, then not again for a while.
    function touched() {
        watching = false;
        stale = true;
        quiet.stop();
        // A window that draws something every few seconds must not have the picture made anew each time.
        rest.interval = Math.max(2000, 30000 - (Date.now() - began));
        rest.restart();
    }

    function mark(window) {
        const now = Object.assign({}, marked);
        now[String(window.internalId)] = true;
        marked = now;
        if (ov.covering) {
            ov.wake();
        }
        if (window.desktopWindow) {
            backgroundMarked = true;
            if (ov.visible && !ov.starting) {
                ov.pictured = false;
            }
        }
    }

    // Copies what the picture windows show into memory, where the overview can use it from its own window.
    function grab() {
        pending = {};
        pendingBackgrounds = {};
        for (const name in pictures) {
            ov.views[name]?.grabWallpaper(result => {
                if (root.busy) {
                    root.pendingBackgrounds[name] = result;
                }
            });
            const picture = pictures[name];
            const size = Qt.size(Math.round(picture.width * picture.Screen.devicePixelRatio),
                                 Math.round(picture.height * picture.Screen.devicePixelRatio));
            picture.holder.grabToImage(result => {
                if (root.busy) {
                    root.pending[name] = result;
                }
            }, size);
        }
    }

    function keepGrabs() {
        for (const name in pictures) {
            if (!pending[name]) {
                return false;
            }
        }
        // Only the addresses are kept: the items that show the pictures hold on to them, and a second copy of each
        // would stay in memory otherwise.
        const now = {};
        for (const name in pending) {
            now[name] = pending[name].url;
        }
        grabs = now;
        backgrounds = pendingBackgrounds;
        pending = {};
        pendingBackgrounds = {};
        return true;
    }

    function hide() {
        shown = false;
    }

    function changed() {
        fresh = false;
        again = busy;
        settle.restart();
        if (ov.visible && !ov.starting) {
            ov.pictured = false;
        }
    }

    function refresh() {
        if (!software || !ready || !ov.instant || ov.visible || ov.starting || busy) {
            return;
        }
        busy = true;
        again = false;
        stale = false;
        marked = {};
        backgroundMarked = false;
        renewed();
        watching = true;
        rest.stop();
        quiet.stop();
        step = 0;
        filledAt = -1;
        drawn = false;
        grabbedAt = 0;
        began = Date.now();
        ov.posing = true;
        ov.pose(1);
        for (const name in ov.views) {
            const picture = pictures[name];
            if (picture) {
                ov.views[name].prepare();
                ov.views[name].parent = picture.holder;
            }
        }
    }

    function release() {
        for (const name in ov.views) {
            ov.views[name].parent = shelf;
        }
        ov.pose(0);
        ov.posing = false;
        busy = false;
    }

    Timer {
        id: settle
        interval: root.slow ? 1500 : 400
        onTriggered: root.refresh()
    }

    // After a window drew something new, wait, then listen again. If all stays quiet, make a new picture.
    Timer {
        id: rest
        interval: 2000
        onTriggered: {
            root.watching = true;
            quiet.restart();
        }
    }
    Timer {
        id: quiet
        interval: 1000
        onTriggered: {
            if (root.stale && !root.ov.visible) {
                root.changed();
            }
        }
    }

    // The window pictures inside the overview are made by KWin while it draws a frame of the screen.
    // A dot in the corner that changes makes it draw frames, then the picture is taken.
    Timer {
        interval: 25
        repeat: true
        running: root.busy
        onTriggered: {
            root.step++;
            if (!root.grabbedAt) {
                // Taken when KWin has made the pictures of the windows and they are drawn. How soon that is depends
                // on how busy the computer is. After two seconds it is taken as it is.
                if (root.step >= 6 && root.drawn && root.step - root.filledAt >= 4 || root.step >= 80) {
                    root.grabbedAt = root.step;
                    root.grab();
                }
            } else if (root.step - root.grabbedAt >= 4 && Object.keys(root.pending).length === Object.keys(root.pictures).length
                       || root.step - root.grabbedAt >= 40) {
                root.slow = Date.now() - root.began > 800;
                root.release();
                if (root.again) {
                    settle.restart();
                } else {
                    root.fresh = root.keepGrabs();
                    gc();
                }
            }
        }
    }

    // (A window written directly inside an item stays hidden here, one from an Instantiator is shown.)
    Instantiator {
        model: 1
        delegate: Window {
            flags: root.flags
            onClosing: close => close.accepted = false
            color: root.step % 2 ? "#01000000" : "#02000000"
            visible: root.ready
            x: root.busy && root.ov.primaryView ? root.ov.primaryView.screen.geometry.x : -30000
            y: root.ov.primaryView ? root.ov.primaryView.screen.geometry.y : 0
            width: 1
            height: 1
            // The icons that are loaded ahead (Warm.qml). They lie outside this window's one pixel, and in this
            // window because a window of their own would count as a change and have the picture redrawn.
            // They have the colours of the search page.
            // With "key", the picture of the icon is kept (Icons.qml).
            Kirigami.Icon {
                id: drawn
                readonly property real size: root.icon === null ? 24 : root.icon.pixels / Screen.devicePixelRatio
                x: 8
                width: size
                height: size
                roundToIconSize: false
                Kirigami.Theme.inherit: false
                Kirigami.Theme.textColor: root.ov.theme.fg
                source: root.icon !== null ? root.icon.source : null
            }
            Connections {
                target: root
                function onIconChanged() {
                    const icon = root.icon;
                    if (icon !== null && icon.key) {
                        root.taking = drawn.grabToImage(result => {
                            root.taking = false;
                            root.ov.icons.keep(icon.key, result);
                        }, Qt.size(icon.pixels, icon.pixels));
                    }
                }
            }
        }
    }

    // KWin makes the pictures of all windows together, but does not tell when. This window shows nothing but one of
    // them, so it is drawn at that moment.
    Instantiator {
        model: 1
        delegate: Window {
            flags: root.flags
            onClosing: close => close.accepted = false
            color: "transparent"
            visible: root.ready && root.ov.instant
            x: -30000
            width: 1
            height: 1
            onFrameSwapped: {
                if (root.busy) {
                    root.filledAt = root.step;
                    root.drawn = false;
                }
            }
            KWin.WindowThumbnail {
                width: 1
                height: 1
                client: root.busy ? root.view?.wallpaperWindow ?? KWin.Workspace.stackingOrder[0] ?? null : null
            }
        }
    }

    // The dock and the search field of the main screen, for when there is no picture. They are windows of their own,
    // no larger than they have to be, because KWin draws everything again that such a window covers.
    component Part: Window {
        required property rect place
        readonly property var screenAt: root.view ? root.view.screen.geometry : Qt.rect(0, 0, 1, 1)
        flags: root.flags
        onClosing: close => close.accepted = false
        color: "transparent"
        visible: root.software && root.ready && root.ov.instant && root.view !== null
        x: (root.shown ? 0 : -30000) + screenAt.x + place.x
        y: screenAt.y + place.y
        width: Math.max(1, place.width)
        height: Math.max(1, place.height)
    }
    Instantiator {
        model: root.view ? 1 : 0
        delegate: Part {
            place: root.view ? root.view.dashRect : Qt.rect(0, 0, 1, 1)
            Dash {
                ov: root.ov
                view: root.view
                maxWidth: root.view?.dashMaxWidth ?? 1000
                maxHeight: root.view?.dashMaxHeight ?? 200
            }
        }
    }
    Instantiator {
        model: root.view ? 1 : 0
        delegate: Part {
            place: root.view ? root.view.entryRect : Qt.rect(0, 0, 1, 1)
            SearchEntry {
                ov: root.ov
                still: true
            }
        }
    }

    Instantiator {
        model: root.software ? Object.keys(root.ov.views) : []
        delegate: Window {
            id: picture
            required property string modelData
            onFrameSwapped: {
                root.drawn = root.busy && root.filledAt >= 0;
            }
            readonly property var view: root.ov.views[modelData] ?? null
            readonly property Item holder: holder

            // Without a title. KDE's search for windows still finds it, so Runner.qml leaves out windows without one.
            flags: root.flags
            onClosing: close => close.accepted = false
            color: "transparent"
            visible: root.ready && root.ov.instant && view !== null
            x: (view ? view.screen.geometry.x : 0) - 30000
            y: view ? view.screen.geometry.y : 0
            // Only large while the picture is being made
            readonly property bool large: view !== null && root.busy
            width: large ? view.width : 1
            height: large ? view.height : 1

            Item {
                id: holder
                width: picture.width
                height: picture.height
            }
        }
        onObjectAdded: (index, object) => {
            root.pictures[object.modelData] = object;
            root.changed();
        }
        onObjectRemoved: (index, object) => {
            if (root.busy) {
                root.release();
            }
            delete root.pictures[object.modelData];
            root.changed();
        }
    }

    Instantiator {
        model: root.software ? root.ov.windowModel : []
        delegate: QtObject {
            id: watch
            required property var window
            readonly property var subject: root.ov.apps.isAppWindow(window) ? window : null
            readonly property Connections moves: Connections {
                target: watch.subject
                function onFrameGeometryChanged() {
                    root.changed();
                }
                function onMinimizedChanged() {
                    root.changed();
                }
                function onDesktopsChanged() {
                    root.changed();
                }
                function onOutputChanged() {
                    root.changed();
                }
            }
            // What the picture shows: apps, the wallpaper and a panel at the top. A window that has been marked is
            // not listened to any more, except to find out when it has become quiet.
            readonly property bool pictured: subject !== null || window.desktopWindow
                || window.dock && window.output && window.y - window.output.geometry.y < 20
            property bool marked: false
            readonly property Connections draws: Connections {
                target: watch.pictured && (root.watching || !watch.marked) ? watch.window : null
                function onDamaged() {
                    if (!watch.marked) {
                        watch.marked = true;
                        root.mark(watch.window);
                    }
                    if (root.watching) {
                        root.touched();
                    }
                }
            }
            readonly property Connections renewals: Connections {
                target: root
                function onRenewed() {
                    watch.marked = false;
                }
            }
        }
        onObjectAdded: root.changed()
        onObjectRemoved: root.changed()
    }

    Connections {
        target: KWin.Workspace
        function onCurrentDesktopChanged() {
            root.changed();
        }
        function onCurrentActivityChanged() {
            root.changed();
        }
        function onDesktopsChanged() {
            root.changed();
        }
    }

    Connections {
        target: root.ov
        function onVisibleChanged() {
            // The picture is still right unless something changed while the overview was open.
            if (!root.ov.visible && !root.fresh) {
                settle.restart();
            }
        }
        function onInstantChanged() {
            root.changed();
        }
    }

    Connections {
        target: root.ov.apps
        function onPinnedChanged() {
            root.changed();
        }
        function onUnpinnedRunningChanged() {
            root.changed();
        }
    }

    Connections {
        target: root.ov
        function onConfigurationChanged() {
            root.changed();
        }
        function onPrimaryViewChanged() {
            root.changed();
        }
    }

    Timer {
        interval: 2000
        running: true
        onTriggered: {
            root.ready = true;
            root.changed();
        }
    }
}
