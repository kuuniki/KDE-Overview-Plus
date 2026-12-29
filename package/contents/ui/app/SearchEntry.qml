// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami

FocusScope {
    id: root

    required property var ov
    property alias text: input.text
    readonly property int cursor: input.cursorPosition
    readonly property bool atEnd: input.cursorPosition === input.text.length
    readonly property var theme: ov.theme
    // True for the copy that only shows what the field looks like
    property bool still: false
    signal key(var event)
    // Typed letters that are not in the field yet
    property string pending: ""

    // Holds a typed letter back. False if this key is not one to hold.
    function hold(event) {
        if (still || ov.menuOpen || event.text.length !== 1 || event.text <= " " || event.text === "\x7f"
                || (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
                || !atEnd || input.selectedText !== "") {
            return false;
        }
        pending += event.text;
        holdTimer.start();
        ov.askedText = input.text + pending;
        return true;
    }

    function moveCursor(position) {
        input.cursorPosition = Math.min(position, input.length);
    }

    function press(event) {
        if (hold(event)) {
            event.accepted = true;
            return;
        }
        flush();
        key(event);
    }

    function flush() {
        holdTimer.stop();
        if (pending !== "") {
            const letters = pending;
            pending = "";
            input.insert(input.length, letters);
        }
    }

    // Longer than this, and the letter appears without the other results.
    Timer {
        id: holdTimer
        interval: 25
        onTriggered: root.flush()
    }
    Connections {
        target: root.still ? null : root.ov
        function onAnswerReady() {
            root.flush();
        }
        function onSearchTextChanged() {
            if (root.ov.searchText !== input.text + root.pending && root.pending !== "") {
                holdTimer.stop();
                root.pending = "";
            }
        }
    }

    width: 370
    height: 37

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: hover.hovered && !root.still ? root.theme.entryHover : root.theme.entry
        border.width: root.ov.searching ? 2 : 0
        border.color: root.theme.accent
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.IBeamCursor
    }

    Kirigami.Icon {
        id: icon
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        height: 16
        visible: !root.ov.asleep
        source: "search-symbolic"
        color: root.theme.fg
        isMask: true
    }

    Text {
        anchors.left: input.left
        anchors.verticalCenter: parent.verticalCenter
        visible: input.text.length === 0 && !root.ov.asleep
        text: "Type to search"
        color: root.theme.hint
        font.pixelSize: root.theme.fontSize
    }

    TextInput {
        id: input
        focus: !root.still
        enabled: !root.still
        anchors.left: icon.right
        anchors.leftMargin: 6
        anchors.right: clear.left
        anchors.rightMargin: 6
        height: parent.height
        verticalAlignment: TextInput.AlignVCenter
        clip: true
        color: root.theme.fg
        selectionColor: root.theme.accent
        selectedTextColor: "white"
        font.pixelSize: root.theme.fontSize
        onTextChanged: {
            if (!root.still) {
                root.ov.searchText = text;
            }
        }
        Keys.priority: Keys.BeforeItem
        Keys.onPressed: event => root.press(event)
    }

    Item {
        id: clear
        anchors.right: parent.right
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        width: 26
        height: 26
        visible: input.text.length > 0
        Kirigami.Icon {
            anchors.centerIn: parent
            width: 16
            height: 16
            source: "edit-clear-symbolic"
            color: root.theme.fg
            isMask: true
        }
        TapHandler {
            onTapped: root.ov.searchText = ""
        }
        HoverHandler {
            cursorShape: Qt.ArrowCursor
        }
    }
}
