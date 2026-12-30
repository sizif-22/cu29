import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

// All apps. Grows out of its button in the dock. Type to search, arrows and Enter to open.
// Escape, Super+Space or a click outside closes it.
Scope {
    id: root
    readonly property real pace: Island.pace
    readonly property int wide: 900
    readonly property int tall: 700
    readonly property int around: 60        // room for the shadow and the bounce
    readonly property int below: 108        // the dock
    property bool alive: false
    property bool grown: false
    property bool settled: false
    readonly property var window: panel
    function menu(entry, x, y) { Apps.menu = { id: Apps.same(entry.id), x: (panel.screen.width - panel.width) / 2 + x, y: panel.screen.height - panel.height + y, name: Apps.label(entry) }; }
    property var chosen: null               // the app being started
    Connections {
        target: Apps
        function onOpenChanged() {
            if (Apps.open) {
                Panels.only(null); leave.stop(); root.chosen = null; root.alive = true; panel.mouse = Qt.point(-1, -1);
                glider.stop(); grid.contentY = grid.originY; grid.currentIndex = 0; panel.marked = false;
                grow.start();
            } else { grow.stop(); settle.stop(); root.settled = false; root.grown = false; leave.restart(); }
        }
    }
    Timer { id: grow; interval: 30; onTriggered: { root.grown = true; settle.restart(); panel.play(); input.forceActiveFocus(); } }
    Timer { id: settle; interval: 460 * root.pace; onTriggered: root.settled = true }
    Timer { id: leave; interval: 270 * root.pace; onTriggered: { root.alive = false; Apps.query = ""; panel.group = 0; } }

    PanelWindow {
        visible: Apps.open
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "cu29-outside"
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        MouseArea { anchors.fill: parent; onClicked: Apps.open = false }
    }
    // Only the blur, once the shape is there. See Sheet.qml.
    PanelWindow {
        visible: root.settled
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "cu29-apps"
        exclusionMode: ExclusionMode.Ignore
        anchors.bottom: true
        margins.bottom: root.below
        implicitWidth: root.wide; implicitHeight: root.tall
        color: "#01000000"
        mask: Region {}
    }
    PanelWindow {
        id: panel
        visible: root.alive
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "cu29-launcher"
        WlrLayershell.keyboardFocus: Apps.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors.bottom: true
        implicitWidth: root.wide + root.around * 2
        implicitHeight: root.tall + root.below + root.around
        color: "transparent"
        mask: Region { item: sheet }

        property int group: 0
        property bool marked: false         // the selection shows once the mouse or a key moved
        signal play
        property point mouse: Qt.point(-1, -1)      // tiles moving under a mouse that rests do not count
        function moved(p) { const far = mouse.x >= 0 && Math.hypot(p.x - mouse.x, p.y - mouse.y) > 2; if (far || mouse.x < 0) mouse = p; return far; }
        readonly property bool searching: Apps.query.trim() !== ""
        readonly property var found: {
            const q = Apps.query.trim().toLowerCase();
            const rank = e => {
                const n = Apps.label(e).toLowerCase();
                return !q ? 1 : n.startsWith(q) ? 4 : n.split(/\s+/).some(w => w.startsWith(q)) ? 3 : n.includes(q) ? 2 : [e.name, e.genericName, e.comment, ...e.keywords].join(" ").toLowerCase().includes(q) ? 1 : 0;
            };
            return Apps.all.filter(e => q || group === 0 || Apps.groupOf(e) === group).map(e => ({ entry: e, rank: rank(e) })).filter(r => r.rank > 0)
                .sort((a, b) => b.rank - a.rank || Apps.label(a.entry).localeCompare(Apps.label(b.entry))).map(r => r.entry);
        }
        readonly property var often: searching || group !== 0 ? [] : Apps.often
        function launch(entry) { if (!entry) return; root.chosen = entry; Apps.open = false; Apps.start(entry.id); }
        // An app dragged to the dock: a copy of its icon follows the mouse, over everything.
        function lift(entry, x, y) { fly.stop(); ghost.entry = entry; ghost.homeX = ghost.x = x; ghost.homeY = ghost.y = y; ghost.opacity = 1; ghost.scale = 1.12; }
        function carry(x, y) {
            ghost.x = x - ghost.width / 2; ghost.y = y - ghost.height / 2;
            Apps.carry = { id: Apps.same(ghost.entry.id), x: (screen.width - width) / 2 + x, y: screen.height - height + y };
        }
        function release() {
            const taken = Apps.taken;
            if (taken) Apps.carryDropped();
            Apps.carry = null;
            fly.taken = taken; fly.start();
        }
        function pick(i) {
            if (i < 0 || i >= grid.count) return;
            grid.currentIndex = i; marked = true;
            // Keep a row of room above and below.
            const y = grid.currentItem ? grid.currentItem.y : 0, at = glider.moving ? glider.target : grid.contentY;
            if (i < grid.columns) glider.to(grid.originY);
            else if (y - 24 < at) glider.to(y - 24);
            else if (y + grid.cellHeight + 24 > at + grid.height) glider.to(y + grid.cellHeight + 24 - grid.height);
        }

        Tile {
            id: ghost
            property var entry: null
            property real homeX: 0
            property real homeY: 0
            z: 5
            visible: entry !== null
            width: 58; height: 58
            glyph: Apps.glyphs[entry?.id] ?? ""
            icon: entry?.icon ?? ""
            letter: entry ? Apps.label(entry)[0].toUpperCase() : ""
            tone: Apps.tone(entry)
            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            // Taken: it sinks into its place. Else it goes back.
            SequentialAnimation {
                id: fly
                property bool taken: false
                ParallelAnimation {
                    NumberAnimation { target: ghost; property: "opacity"; to: 0; duration: fly.taken ? 140 : 300; easing.type: Easing.InQuad }
                    NumberAnimation { target: ghost; property: "scale"; to: 0.9; duration: 200 }
                    NumberAnimation { target: ghost; property: "x"; to: fly.taken ? ghost.x : ghost.homeX; duration: 280; easing.type: Easing.OutCubic }
                    NumberAnimation { target: ghost; property: "y"; to: fly.taken ? ghost.y : ghost.homeY; duration: 280; easing.type: Easing.OutCubic }
                }
                ScriptAction { script: ghost.entry = null }
            }
        }
        RectangularShadow {
            anchors.fill: sheet
            radius: sheet.radius
            offset.y: 10
            blur: 34
            color: "#80000000"
            opacity: root.settled ? 0 : sheet.opacity
            Behavior on opacity { NumberAnimation { duration: 200 * root.pace } }
        }
        Rectangle {
            id: sheet
            readonly property real startX: Apps.fromX - ((panel.screen?.width ?? 1920) - panel.width) / 2 - 27
            x: root.grown ? root.around : startX
            y: root.grown ? root.around : panel.height - 80
            width: root.grown ? root.wide : 54
            height: root.grown ? root.tall : 54
            radius: root.grown ? 24 : 16
            opacity: root.grown ? 1 : 0
            color: root.settled ? "#d91b1613" : "#fa1b1613"
            clip: true
            Behavior on x { enabled: root.alive; NumberAnimation { duration: (root.grown ? 450 : 260) * root.pace; easing.type: root.grown ? Easing.OutBack : Easing.OutCubic; easing.overshoot: 0.6 } }
            Behavior on y { enabled: root.alive; NumberAnimation { duration: (root.grown ? 450 : 260) * root.pace; easing.type: root.grown ? Easing.OutBack : Easing.OutCubic; easing.overshoot: 0.6 } }
            Behavior on width { enabled: root.alive; NumberAnimation { duration: (root.grown ? 450 : 260) * root.pace; easing.type: root.grown ? Easing.OutBack : Easing.OutCubic; easing.overshoot: 0.6 } }
            Behavior on height { enabled: root.alive; NumberAnimation { duration: (root.grown ? 450 : 260) * root.pace; easing.type: root.grown ? Easing.OutBack : Easing.OutCubic; easing.overshoot: 0.6 } }
            Behavior on radius { enabled: root.alive; NumberAnimation { duration: (root.grown ? 450 : 260) * root.pace; easing.type: Easing.OutCubic } }
            Behavior on opacity { enabled: root.alive; NumberAnimation { duration: (root.grown ? 110 : 240) * root.pace } }
            Behavior on color { ColorAnimation { duration: 220 * root.pace } }

            Item {
                id: all
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                width: root.wide; height: root.tall
                opacity: root.grown ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: (root.grown ? 240 : 130) * root.pace } }

                // -------------------------------------------------- search
                Rectangle {
                    id: field
                    x: 32; y: 28; width: parent.width - 64
                    height: 54; radius: 17; color: "#14f7dcc0"
                    Icon { id: lens; x: 19; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 22; color: panel.searching ? Theme.copper : Theme.dim }
                    TextInput {
                        id: input
                        anchors { left: lens.right; leftMargin: 14; right: count.left; rightMargin: 14; verticalCenter: parent.verticalCenter }
                        focus: true
                        clip: true
                        color: Theme.ink
                        selectionColor: Theme.copper
                        font { family: Theme.font; pixelSize: 18 }
                        text: Apps.query
                        onTextEdited: { Apps.query = text; glider.stop(); grid.contentY = grid.originY; grid.currentIndex = 0; panel.marked = panel.searching; }
                        Keys.onEscapePressed: if (Apps.menu) Apps.menu = null; else if (panel.searching) { Apps.query = ""; panel.marked = false; } else Apps.open = false
                        Keys.onReturnPressed: panel.launch(panel.found[grid.currentIndex])
                        Keys.onEnterPressed: panel.launch(panel.found[grid.currentIndex])
                        Keys.onPressed: e => {
                            const at = grid.currentIndex, move = { [Qt.Key_Down]: grid.columns, [Qt.Key_Up]: -grid.columns, [Qt.Key_Tab]: 1, [Qt.Key_Backtab]: -1 }[e.key]
                                ?? (panel.searching ? undefined : { [Qt.Key_Right]: 1, [Qt.Key_Left]: -1 }[e.key]);
                            if (move === undefined) return;
                            e.accepted = true;
                            panel.pick(!panel.marked ? at : move === grid.columns ? Math.min(grid.count - 1, at + move) : at + move);
                        }
                        Text { visible: !input.text; text: "Search apps"; color: Theme.dim; font: input.font }
                    }
                    Text { id: count; anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter } visible: panel.searching; text: grid.count === 1 ? "1 app" : grid.count + " apps"; color: Theme.dim; font { family: Theme.font; pixelSize: 14 } }
                }

                // -------------------------------------------------- groups
                Item {
                    id: tabs
                    x: 32; y: 98; width: parent.width - 64; height: 34
                    opacity: panel.searching ? 0.35 : 1
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                    Rectangle {
                        readonly property Item on: row.children[panel.group] ?? null
                        x: on?.x ?? 0; width: on?.width ?? 0; height: parent.height; radius: 11
                        color: Theme.on
                        Behavior on x { NumberAnimation { duration: 320 * root.pace; easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
                        Behavior on width { NumberAnimation { duration: 320 * root.pace; easing.type: Easing.OutCubic } }
                    }
                    Row {
                        id: row
                        spacing: 4
                        Repeater {
                            model: Apps.groups
                            Item {
                                id: tab
                                required property string modelData
                                required property int index
                                width: word.implicitWidth + 30; height: 34
                                Accessible.role: Accessible.PageTab
                                Accessible.name: modelData
                                Rectangle { anchors.fill: parent; radius: 11; color: Theme.hover; visible: hit.containsMouse && panel.group !== tab.index }
                                Text { id: word; anchors.centerIn: parent; text: tab.modelData; color: panel.group === tab.index ? Theme.glyph : Theme.dim; font { family: Theme.font; pixelSize: 15; weight: Font.Medium } }
                                MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; onClicked: { Apps.query = ""; glider.stop(); grid.contentY = grid.originY; grid.currentIndex = 0; panel.marked = false; panel.group = tab.index; } }
                            }
                        }
                    }
                }

                // ---------------------------------------------------- apps
                Item {
                    id: stage
                    x: 20; y: 142; width: parent.width - 40; height: parent.height - 142
                    // The rows fade out at the edges instead of being cut.
                    layer.enabled: true
                    layer.effect: MultiEffect { maskEnabled: true; maskSource: edges; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                    GridView {
                        id: grid
                        readonly property int columns: 6
                        anchors.fill: parent
                        clip: true
                        cellWidth: Math.floor(width / columns); cellHeight: 134
                        model: ScriptModel { values: panel.found }
                        boundsBehavior: Flickable.StopAtBounds
                        interactive: false
                        pixelAligned: false
                        cacheBuffer: 3 * cellHeight
                        highlightFollowsCurrentItem: false
                        topMargin: 0
                        header: Item {
                            width: grid.width; height: panel.often.length ? 218 : 10
                            Behavior on height { enabled: root.settled; NumberAnimation { duration: 260 * root.pace; easing.type: Easing.OutCubic } }
                            Text { x: 20; color: Theme.dim; font { family: Theme.font; pixelSize: 14; weight: Font.Medium } visible: panel.often.length > 0; y: 8; text: "Often used" }
                            Row {
                                y: 40
                                Repeater {
                                    model: ScriptModel { values: panel.often }
                                    AppCell { required property var modelData; required property int index; panel: root.window; going: root.chosen === modelData; onMenu: (x, y) => root.menu(modelData, x, y); entry: modelData; place: index; onEntered: panel.marked = false }
                                }
                            }
                            Text { x: 20; color: Theme.dim; font { family: Theme.font; pixelSize: 14; weight: Font.Medium } visible: panel.often.length > 0; y: 186; text: "All apps" }
                        }
                        footer: Item { width: 1; height: 26 }
                        // One selection that glides to the app under the mouse or the arrow keys.
                        highlight: Rectangle {
                            visible: opacity > 0
                            opacity: panel.marked && grid.count ? 1 : 0
                            x: (grid.currentItem?.x ?? 0) + 6; y: (grid.currentItem?.y ?? 0) + 4
                            width: grid.cellWidth - 12; height: grid.cellHeight - 8; radius: 20
                            color: "#1cf7dcc0"
                            Behavior on x { enabled: panel.marked; NumberAnimation { duration: 190 * root.pace; easing.type: Easing.OutCubic } }
                            Behavior on y { enabled: panel.marked; NumberAnimation { duration: 190 * root.pace; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 140 * root.pace } }
                        }
                        SmoothWheel { id: glider; list: grid; step: 268; pull: 11; gain: 1.8 }     // two rows per notch
                        delegate: AppCell {
                            panel: root.window; going: root.chosen === modelData; onMenu: (x, y) => root.menu(modelData, x, y)
                            required property var modelData
                            required property int index
                            entry: modelData
                            place: index + (panel.often.length ? 6 : 0)
                            onEntered: { grid.currentIndex = index; panel.marked = true; }
                        }
                        // While typing or changing the group, apps glide to their new places.
                        add: Transition { ParallelAnimation {
                            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 * root.pace }
                            NumberAnimation { property: "scale"; from: 0.8; to: 1; duration: 280 * root.pace; easing.type: Easing.OutCubic } } }
                        remove: Transition { ParallelAnimation {
                            NumberAnimation { property: "opacity"; to: 0; duration: 120 * root.pace }
                            NumberAnimation { property: "scale"; to: 0.8; duration: 120 * root.pace } } }
                        displaced: Transition { ParallelAnimation {
                            NumberAnimation { properties: "x,y"; duration: 320 * root.pace; easing.type: Easing.OutCubic }
                            NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 * root.pace } } }
                        move: displaced
                    }
                    Text { visible: !panel.found.length; anchors.centerIn: parent; textFormat: Text.PlainText; text: "No app matches “" + Apps.query + "”"; color: Theme.dim; font { family: Theme.font; pixelSize: 17 } }
                }
                Rectangle {
                    id: edges
                    width: stage.width; height: stage.height
                    visible: false
                    layer.enabled: true
                    readonly property real above: Math.min(1, Math.max(0, grid.contentY - grid.originY) / 40)
                    readonly property real under: Math.min(1, Math.max(0, glider.last - grid.contentY) / 40)
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 1 - edges.above) }
                        GradientStop { position: 0.07; color: "white" }
                        GradientStop { position: 0.9; color: "white" }
                        GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 1 - edges.under) }
                    }
                }
                // Where you are in the list. Shows while it moves.
                Rectangle {
                    readonly property real part: Math.min(1, grid.height / Math.max(1, grid.contentHeight))
                    anchors.right: parent.right; anchors.rightMargin: 9
                    y: stage.y + 14 + (stage.height - 34 - height) * (grid.contentY - grid.originY) / Math.max(1, glider.last - glider.first)
                    width: 4; height: Math.max(40, (stage.height - 34) * part); radius: 2
                    color: Theme.copper
                    opacity: part < 1 && (glider.moving || rest.running) ? 0.8 : 0
                    Behavior on opacity { NumberAnimation { duration: 260 } }
                    Timer { id: rest; interval: 500 }
                    Connections { target: glider; function onMovingChanged() { rest.restart(); } }
                }
            }
        }
    }
}
