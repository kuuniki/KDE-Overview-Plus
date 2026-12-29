// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami

// The icon of an app, as a finished picture where there is one (Icons.qml)
Kirigami.Icon {
    id: root

    required property var ov
    required property var view
    property var icon: null
    // While it is out of sight, an icon without a finished picture stays empty, because loading it takes time.
    property bool needed: true
    readonly property string name: typeof icon === "string" ? icon : ""
    readonly property int pixels: Math.round(width * view.screen.devicePixelRatio)
    readonly property var picture: name !== "" ? ov.icons.images[ov.icons.keyOf(name, pixels)]?.image : undefined

    function ask() {
        // The other screens have no apps, and no right size for them either.
        if (view.primary) {
            ov.icons.want(name, pixels);
        }
    }
    onNameChanged: Qt.callLater(ask)
    onPixelsChanged: Qt.callLater(ask)
    Component.onCompleted: Qt.callLater(ask)
    Connections {
        target: root.view
        function onPrimaryChanged() {
            Qt.callLater(root.ask);
        }
    }
    Connections {
        target: root.ov.icons
        function onRenewed() {
            Qt.callLater(root.ask);
        }
    }

    roundToIconSize: false
    source: picture !== undefined ? picture : needed && icon ? icon : null
}
