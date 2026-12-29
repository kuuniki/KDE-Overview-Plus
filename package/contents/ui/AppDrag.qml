// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick

// Lets an app icon be dragged onto the dash
DragHandler {
    required property var ov
    required property var app
    target: null
    enabled: app !== null
    onActiveChanged: {
        if (active) {
            ov.dragApp = app;
        } else if (ov.isDragged(app)) {
            ov.dropApp(app, ov.dragPos);
            ov.dragApp = null;
        }
    }
    onCentroidChanged: {
        if (active) {
            ov.dragPos = ov.toGlobal(parent, centroid.position);
        }
    }
}
