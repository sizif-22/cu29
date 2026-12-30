import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Click opens an app, goes to its window, or minimizes it when it is in front. Middle click opens another window. Drag to change the order,
// drag an app here from the app menu to pin it, right click for the menu.
PanelWindow {
    id: dock
    property Item over: null
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "cu29-dock"
    anchors.bottom: true
    property bool filled: false     // a window covers the whole screen
    property Edge edge
    visible: !filled || edge.peek || Apps.menu !== null || held !== ""
    margins.bottom: 14
    exclusiveZone: filled ? 0 : 78
    implicitHeight: 80
    implicitWidth: row.width + 24
    color: "transparent"

    Rectangle { anchors.fill: parent; radius: 24; color: Theme.glass }
    HoverHandler { onHoveredChanged: dock.edge.inside = hovered }

    // ------------------------------------------------- places and dragging
    readonly property int step: 68
    property string held: ""        // the app being dragged
    property real heldX: 0
    property int heldAt: 0          // its place among all
    property bool coming: false     // it comes from the app menu, which draws it
    readonly property var kept: Apps.pinned.filter(id => id !== held)
    readonly property var loose: Apps.others.filter(id => id !== held)
    readonly property bool lands: held !== "" && (coming || Apps.pinned.includes(held) || heldAt <= kept.length && heldX < step * (kept.length + 1) + 10)
    readonly property var arranged: {
        if (!held) return [...kept, ...loose];
        if (lands) return [...kept.slice(0, heldAt), held, ...kept.slice(heldAt)];
        const o = Apps.others.slice(); return [...kept, ...o];
    }
    readonly property var line: held && lands ? [...arranged, ...loose] : arranged
    readonly property int fixed: kept.length + (lands ? 1 : 0)
    readonly property int gap: line.length > fixed && fixed > 0 ? 15 : 0
    function spot(id) { const i = line.indexOf(id); return step * (i + 1) + (i >= fixed ? gap : 0); }
    function drag(id, x) {
        held = id;
        heldX = Math.max(step - 12, Math.min(row.width - 50, x));
        heldAt = Math.max(0, Math.min(kept.length, Math.round(heldX / step) - 1));
    }
    function drop() {
        if (lands) { const after = kept[heldAt], hidden = Apps.pins.filter(p => p !== held); Apps.pin(held, after ? hidden.indexOf(after) : hidden.length); }
        held = "";
    }

    Connections {
        target: Apps
        function onCarryChanged() {
            const c = Apps.carry;
            if (c && c.y > dock.screen.height - 118) { dock.coming = true; dock.drag(c.id, c.x - (dock.screen.width - dock.width) / 2 - row.x - 31); }
            else if (dock.coming) { dock.held = ""; dock.coming = false; }
            Apps.taken = dock.coming;
        }
        function onCarryDropped() { if (dock.coming) { dock.drop(); dock.coming = false; } }
    }

    // Where each window's icon is, for the window manager: a minimized window shrinks into it.
    readonly property string places: {
        const left = ((screen?.width ?? 1920) - width) / 2 + row.x + 31, top = (screen?.height ?? 1080) - 14 - height + row.y + 31;
        return Niri.windows.filter(w => w.app_id).map(w => [w, line.indexOf(Apps.owner(w.app_id))]).filter(p => p[1] >= 0)
            .map(p => p[0].id + " " + Math.round(left + spot(line[p[1]])) + " " + Math.round(top)).sort().join("\n") + "\n";
    }
    onPlacesChanged: if (!held) note.restart()
    Timer { id: note; interval: 60; onTriggered: spots.setText(dock.places) }
    FileView { id: spots; path: Quickshell.env("XDG_RUNTIME_DIR") + "/cu29-dock"; printErrors: false }

    component Slot: Item {
        id: slot
        property string name
        property bool running: false
        property bool lifted: false
        default property alias content: face.data
        readonly property alias hovered: mouse.containsMouse
        signal clicked
        signal middleClicked
        signal rightClicked
        signal dragged(real by)
        signal dropped
        property bool movable: false
        property string count           // new messages
        property bool quiet: false      // notifications paused
        width: 62; height: 70
        z: lifted ? 2 : 0
        Accessible.role: Accessible.Button
        Accessible.name: name + (running ? ", open" : "")
        Item {
            id: face
            x: 4; y: slot.lifted ? -2 : 4; width: 54; height: 54
            scale: slot.lifted ? 1.12 : mouse.pressed ? 0.96 : mouse.containsMouse ? 1.08 : 1
            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }
        Rectangle {
            z: 3
            visible: slot.quiet || slot.count !== ""
            x: 60 - width; y: slot.lifted ? -6 : 0
            width: Math.max(21, number.implicitWidth + 11); height: 21; radius: 10.5
            color: slot.quiet ? "#3a302a" : Theme.cream
            border { width: 2; color: "#1b1613" }
            Text { id: number; visible: !slot.quiet; anchors.centerIn: parent; text: slot.quiet ? "" : slot.count; color: "#231710"; font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold } }
            Icon { visible: slot.quiet; anchors.centerIn: parent; name: "bellOff"; size: 13; color: Theme.cream }
        }
        property bool parked: false
        // Orange: open. Grey: minimized.
        Rectangle { visible: slot.running; opacity: slot.lifted ? 0 : 1; x: 24; y: 64; width: 14; height: 4; radius: 2; color: slot.parked ? Theme.dim : Theme.copper }
        MouseArea {
            id: mouse
            property real from: 0
            property bool moved: false
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            cursorShape: slot.lifted ? Qt.ClosedHandCursor : Qt.ArrowCursor
            onPressed: e => { from = mapToItem(null, e.x, 0).x; moved = false; if (e.button === Qt.RightButton) slot.rightClicked(); }
            onPositionChanged: e => {
                if (!slot.movable || !(pressedButtons & Qt.LeftButton)) return;
                const by = mapToItem(null, e.x, 0).x - from;
                if (moved || Math.abs(by) > 7) { moved = true; slot.dragged(by); }
            }
            onReleased: if (moved) slot.dropped()
            onCanceled: if (moved) slot.dropped()
            onClicked: e => { if (!moved && e.button !== Qt.RightButton) e.button === Qt.MiddleButton ? slot.middleClicked() : slot.clicked(); }
            onContainsMouseChanged: if (containsMouse) dock.over = slot; else if (dock.over === slot) dock.over = null
        }
    }

    Item {
        id: row
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 8 }
        width: dock.step * (dock.line.length + 1) - 6 + dock.gap; height: 70
        Slot {
            id: allApps
            name: "All apps"
            Binding { target: Apps; property: "fromX"; value: ((dock.screen?.width ?? 1920) - dock.width) / 2 + 12 + 31 }
            onClicked: Apps.open = !Apps.open
            // The crystal turns to its next point under the pointer, and back when it leaves.
            Icon {
                anchors.centerIn: parent; name: "launcher"; size: 34
                rotation: allApps.hovered ? 60 : 0
                Behavior on rotation { NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
            }
        }
        // Between your apps and those that are only open.
        Rectangle { visible: dock.gap > 0; x: dock.step * (dock.fixed + 1) + 3; y: 12; width: 1.5; height: 38; radius: 1; color: "#30f7dcc0"; Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } } }
        Repeater {
            // The apps themselves; their places come from spot(), so a move only slides them.
            model: ScriptModel { values: [...Apps.pinned, ...Apps.others] }
            Slot {
                id: app
                required property string modelData
                readonly property var about: Apps.info(modelData)
                readonly property var wins: Apps.wins(modelData)
                readonly property real spot: dock.spot(modelData)
                property real off: 0
                property real start: 0
                property bool placed: false
                Component.onCompleted: placed = true
                x: spot
                Behavior on x { enabled: app.placed && !app.lifted; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                transform: Translate { x: app.lifted ? dock.heldX - app.x : app.off }
                NumberAnimation { id: settle; target: app; property: "off"; to: 0; duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                movable: true
                lifted: dock.held === modelData
                opacity: lifted && dock.coming ? 0 : 1
                quiet: Quiet.off(modelData)
                count: modelData === Extras.whatsapp && Chats.waiting > 0 ? String(Chats.waiting) : ""
                name: about.name
                running: wins.length > 0
                parked: running && wins.every(w => w.workspace_id === Niri.parkingId)
                onClicked: Apps.press(modelData)
                onMiddleClicked: Apps.start(modelData)
                onRightClicked: Apps.menu = { id: modelData, x: (dock.screen.width - dock.width) / 2 + mapToItem(null, width / 2, 0).x, y: dock.screen.height - 104 }
                onDragged: by => { if (!lifted) start = x; dock.drag(modelData, start + by); }
                onDropped: { const at = dock.heldX; dock.drop(); off = at - spot; settle.restart(); }
                Tile { anchors.fill: parent; glyph: app.about.icon; icon: app.about.image ?? ""; letter: app.name[0]?.toUpperCase() ?? ""; tone: Apps.shade(app.modelData) }
            }
        }
    }
    Tip {
        screen: dock.screen
        above: true
        distance: 102
        centerX: dock.over ? (dock.screen.width - dock.width) / 2 + row.x + dock.over.x + dock.over.width / 2 : 0
        text: dock.held || Apps.menu ? "" : dock.over?.name ?? ""
    }
}
