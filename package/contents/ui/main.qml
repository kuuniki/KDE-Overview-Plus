// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.kwin as KWin

// What KWin loads. The overview itself is app/Overview.qml.
//
// KWin reads a QML file once and keeps it until logout, so a changed file would not take effect before. Installing gives
// the folder "app" a new name for every version and writes it into config/main.xml, which KWin does read again. So a new
// version starts by loading the effect again.
//
// This file itself is the exception: until the next login the old one is used, together with the new overview.
KWin.SceneEffect {
    id: host

    property QtObject overview: null
    // Read by the updater
    readonly property bool works: overview !== null

    delegate: Item {
        id: holder
        readonly property var screen: KWin.SceneView.screen
        Component.onCompleted: host.overview.attach(holder, screen)
    }

    onActivated: overview.started()
    onDeactivated: overview?.stopped()

    Component.onCompleted: {
        const component = Qt.createComponent(Qt.resolvedUrl(configuration.Folder + "/Overview.qml"));
        if (component.status === Component.Ready) {
            overview = component.createObject(host, {host: host});
        } else {
            console.warn("kde-overview: " + component.errorString());
        }
    }
}
