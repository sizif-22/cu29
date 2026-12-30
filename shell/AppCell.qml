import QtQuick

// One app in the app menu.
Item {
    id: cell
    property var entry
    property int place
    property var panel              // the window that shows it
    property bool going: false      // being started
    signal entered
    signal menu(real x, real y)     // in the window
    property bool carried: false    // being dragged to the dock
    readonly property string name: entry ? Apps.label(entry) : ""
    width: 143; height: 134
    Accessible.role: Accessible.Button
    Accessible.name: name
    Item {
        id: face
        anchors.fill: parent
        // On opening they come up one after the other, from the corner by the dock button.
        property real come: 1
        opacity: cell.carried ? 0.3 : come
        transform: Translate { y: (1 - face.come) * 26 }
        SequentialAnimation {
            id: rise
            PropertyAction { target: face; property: "come"; value: 0 }
            PauseAnimation { duration: (90 + (Math.floor(cell.place / 6) * 34 + cell.place % 6 * 16)) * Island.pace }
            NumberAnimation { target: face; property: "come"; to: 1; duration: 340 * Island.pace; easing.type: Easing.OutCubic }
        }
        Connections { target: panel; function onPlay() { if (cell.place < 36) rise.restart(); } }
        Tile {
            id: tile
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 18 }
            width: 66; height: 66
            scale: cell.going ? 1.3 : area.pressed ? 0.92 : area.containsMouse ? 1.08 : 1
            Behavior on scale { NumberAnimation { duration: 220 * Island.pace; easing.type: Easing.OutBack; easing.overshoot: 2.2 } }
            glyph: Apps.glyphs[cell.entry?.id] ?? ""
            icon: cell.entry?.icon ?? ""
            letter: cell.name[0]?.toUpperCase() ?? ""
            tone: Apps.tone(cell.entry)
        }
        Text {
            anchors { top: tile.bottom; topMargin: 10; left: parent.left; right: parent.right; margins: 9 }
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: cell.name
            color: area.containsMouse ? Theme.cream : Theme.ink
            font { family: Theme.font; pixelSize: 14 }
        }
    }
    MouseArea {
        id: area
        property point from
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: e => from = mapToItem(null, e.x, e.y)
        onPositionChanged: e => {
            const p = mapToItem(null, e.x, e.y);
            if (pressedButtons & Qt.LeftButton) {
                if (!cell.carried && Math.hypot(p.x - from.x, p.y - from.y) > 10) { cell.carried = true; const at = tile.mapToItem(null, 0, 0); panel.lift(cell.entry, at.x, at.y); }
                if (cell.carried) panel.carry(p.x, p.y);
            } else if (panel.moved(p)) cell.entered();
        }
        property bool dragged: false
        function finish() { if (!cell.carried) return; cell.carried = false; dragged = true; panel.release(); }
        onReleased: finish()
        onCanceled: finish()
        onClicked: e => {
            if (dragged) { dragged = false; return; }
            if (e.button === Qt.LeftButton) return panel.launch(cell.entry);
            const p = mapToItem(null, e.x, e.y); cell.menu(p.x, p.y);
        }
    }
}
