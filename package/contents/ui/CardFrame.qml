// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick

// Rounded corners and a shadow for a workspace, as eight small pictures around it (see tests/make-frame.py).
// "amount" grows them from nothing to full size.
Item {
    id: root

    property real amount: 1
    readonly property real corner: 74 * amount
    readonly property real margin: 44 * amount

    visible: amount > 0

    component Piece: Image {
        required property string name
        source: "../images/frame-" + name + ".png"
        asynchronous: false
    }

    Piece { name: "tl"; x: -root.margin; y: -root.margin; width: root.corner; height: root.corner }
    Piece { name: "tr"; x: root.width + root.margin - root.corner; y: -root.margin; width: root.corner; height: root.corner }
    Piece { name: "bl"; x: -root.margin; y: root.height + root.margin - root.corner; width: root.corner; height: root.corner }
    Piece { name: "br"; x: root.width + root.margin - root.corner; y: root.height + root.margin - root.corner; width: root.corner; height: root.corner }
    Piece { name: "t"; x: root.corner - root.margin; y: -root.margin; width: root.width - 2 * (root.corner - root.margin); height: root.margin }
    Piece { name: "b"; x: root.corner - root.margin; y: root.height; width: root.width - 2 * (root.corner - root.margin); height: root.margin }
    Piece { name: "l"; x: -root.margin; y: root.corner - root.margin; width: root.margin; height: root.height - 2 * (root.corner - root.margin) }
    Piece { name: "r"; x: root.width; y: root.corner - root.margin; width: root.margin; height: root.height - 2 * (root.corner - root.margin) }
}
