import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

// The emoji panel. It floats: drag it by any empty part, and it stays open while you work in other windows.
// Type to search in English or Arabic, arrows to move. A click or Enter inserts. Escape, the x or Super + . closes it.
Scope {
    id: root
    property var screen
    readonly property bool open: Emoji.on !== "" && Emoji.on === screen?.name
    readonly property real pace: Island.pace
    readonly property int across: 9
    readonly property int cell: 46
    property bool alive: false
    property bool grown: false
    onOpenChanged: {
        if (open) { leave.stop(); win.put(); alive = true; grow.start(); }
        else { grow.stop(); grown = false; leave.restart(); }
    }
    Timer { id: grow; interval: 30; onTriggered: { root.grown = true; win.home(); input.forceActiveFocus(); } }
    Timer { id: leave; interval: 200 * root.pace; onTriggered: root.alive = false }

    PanelWindow {
        id: win
        screen: root.screen
        visible: root.alive
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "cu29-emoji"
        WlrLayershell.keyboardFocus: !root.open || Emoji.typing ? WlrKeyboardFocus.None : WlrKeyboardFocus.OnDemand
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        mask: Region { item: place }

        // Where it was left, but always inside the screen. The first time: at the bottom, in the middle.
        function put() {
            const w = root.screen?.width ?? 1920, h = root.screen?.height ?? 1080, at = Emoji.place;
            place.x = Math.round(Math.max(8, Math.min(w - place.width - 8, at.x < 0 ? (w - place.width) / 2 : at.x)));
            place.y = Math.round(Math.max(8, Math.min(h - place.height - 8, at.x < 0 ? h - place.height - 108 : at.y)));
        }

        // Rows of the list: a heading, or up to nine emoji.
        readonly property var rows: {
            const out = [], put = (title, group, items) => {
                if (!items.length) return;
                out.push({ title: title, group: group, items: [] });
                for (let i = 0; i < items.length; i += root.across) out.push({ title: "", group: group, items: items.slice(i, i + root.across) });
            };
            if (!root.alive) return out;
            if (Emoji.query.trim()) { put("Found", -2, Emoji.find(Emoji.query)); return out; }
            const known = new Map(Emoji.all.map(e => [e.text, e]));
            put("Recent", -1, Emoji.shelf.map(t => known.get(t) ?? { text: t, tones: 0, name: "", words: "", group: -1 }));
            for (const g of Emoji.groups) put(g.name, g.id, Emoji.all.filter(e => e.group === g.id));
            return out;
        }
        property int row: 1             // the selected one
        property int col: 0
        property bool marked: false     // it shows once a key moved it, or while searching
        readonly property var chosen: rows[row]?.items[col] ?? null
        property var under: null        // below the mouse
        readonly property var told: under ?? (marked || Emoji.query ? chosen : null)
        function home() { row = 1; col = 0; marked = false; under = null; glider.stop(); list.positionViewAtBeginning(); }
        onRowsChanged: { under = null; if (Emoji.query) home(); else { row = Math.min(row, Math.max(1, rows.length - 1)); } }
        function step(dx, dy) {
            if (!marked && !Emoji.query) { marked = true; return; }
            marked = true; under = null;
            let r = row, c = col + dx;
            const full = i => (rows[i]?.items.length ?? 0) > 0;
            const seek = d => { let i = r + d; while (rows[i] && !full(i)) i += d; return rows[i] ? i : -1; };
            if (dy) { const i = seek(dy); if (i >= 0) r = i; }
            if (c < 0) { const i = seek(-1); if (i < 0) c = 0; else { r = i; c = rows[i].items.length - 1; } }
            else if (dx && c >= rows[r].items.length) { const i = seek(1); if (i < 0) c = col; else { r = i; c = 0; } }
            row = r; col = Math.max(0, Math.min(c, rows[r].items.length - 1));
            glider.stop();
            list.positionViewAtIndex(rows[r - 1]?.title ? r - 1 : r, ListView.Contain); list.positionViewAtIndex(r, ListView.Contain);
        }
        function jump(group) { Emoji.query = ""; input.text = ""; const i = rows.findIndex(r => r.group === group && r.title); if (i < 0) return; glider.stop(); list.positionViewAtIndex(i, ListView.Beginning); }
        readonly property int seen: { const i = list.indexAt(4, list.contentY + 50); return i >= 0 ? rows[i]?.group ?? -1 : -1; }

        // The card grows; this keeps its final place, for the clicks.
        Item { id: place; width: card.width; height: card.height }
        RectangularShadow { anchors.fill: card; radius: card.radius; blur: 34; offset.y: 10; color: "#90000000"; opacity: card.opacity; scale: card.scale; transformOrigin: Item.Bottom }
        Rectangle {
            id: card
            x: place.x; y: place.y
            width: root.across * root.cell + 32; height: 506; radius: 24
            color: "#fa1f1916"
            transformOrigin: Item.Bottom
            scale: root.grown ? 1 : 0.86
            opacity: root.grown ? 1 : 0
            Behavior on scale { NumberAnimation { duration: (root.grown ? 300 : 180) * root.pace; easing.type: root.grown ? Easing.OutBack : Easing.InCubic; easing.overshoot: 1.1 } }
            Behavior on opacity { NumberAnimation { duration: 150 * root.pace } }

            // ------------------------------------------- drag and close
            MouseArea {
                id: grab
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: pressed ? Qt.ClosedHandCursor : mouseY < box.y ? Qt.OpenHandCursor : Qt.ArrowCursor
                drag { target: place; threshold: 3; minimumX: 8; minimumY: 8; maximumX: win.width - place.width - 8; maximumY: win.height - place.height - 8 }
                onReleased: if (drag.active) { Emoji.place = Qt.point(place.x, place.y); Emoji.keep(); }
            }
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 13; width: 40; height: 5; radius: 3; color: grab.pressed ? Theme.copper : "#40f7dcc0"; Behavior on color { ColorAnimation { duration: 140 } } }
            Rectangle {
                anchors { right: parent.right; rightMargin: 12; top: parent.top; topMargin: 5 }
                width: 24; height: 24; radius: 12
                color: shut.containsMouse ? Theme.active : "transparent"
                Accessible.role: Accessible.Button
                Accessible.name: "Close"
                Icon { anchors.centerIn: parent; name: "x"; size: 14; color: shut.containsMouse ? Theme.ink : Theme.dim }
                MouseArea { id: shut; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; onClicked: Emoji.on = "" }
            }

            // ---------------------------------------------- search, tone
            Rectangle {
                id: box
                x: 16; y: 36; width: parent.width - 32 - 50; height: 42; radius: 13
                color: "#17f7dcc0"
                Icon { id: lens; x: 13; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 17; color: Theme.dim }
                TextInput {
                    id: input
                    anchors { left: lens.right; leftMargin: 10; right: parent.right; rightMargin: 12; top: parent.top; bottom: parent.bottom }
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    color: Theme.ink; selectionColor: Theme.copper
                    font { family: Theme.font; pixelSize: 16 }
                    Accessible.name: "Search emoji"
                    onTextChanged: Emoji.query = text
                    Connections { target: Emoji; function onOnChanged() { if (!Emoji.on) input.text = ""; } }
                    Keys.onEscapePressed: Emoji.on = ""
                    Keys.onUpPressed: win.step(0, -1)
                    Keys.onDownPressed: win.step(0, 1)
                    Keys.onLeftPressed: e => { if (text && cursorPosition > 0 && !win.marked) e.accepted = false; else win.step(-1, 0); }
                    Keys.onRightPressed: e => { if (text && cursorPosition < length && !win.marked) e.accepted = false; else win.step(1, 0); }
                    Keys.onReturnPressed: win.enter()
                    Keys.onEnterPressed: win.enter()
                    Text { visible: !input.text; anchors.verticalCenter: parent.verticalCenter; text: "Search in English or Arabic"; color: Theme.dim; font: input.font }
                }
            }
            Rectangle {
                id: skin
                anchors { right: parent.right; rightMargin: 16; top: box.top }
                width: 42; height: 42; radius: 13
                color: skinHit.containsMouse || tones.shown ? Theme.active : "#17f7dcc0"
                Accessible.role: Accessible.Button
                Accessible.name: "Skin tone"
                Text { anchors.centerIn: parent; text: tones.hand(Emoji.tone); font { family: "Noto Color Emoji"; pixelSize: 21 } }
                MouseArea { id: skinHit; anchors.fill: parent; hoverEnabled: true; onClicked: tones.shown = !tones.shown }
            }

            // --------------------------------------------------- groups
            Row {
                id: tabs
                anchors { top: box.bottom; topMargin: 8; horizontalCenter: parent.horizontalCenter }
                Repeater {
                    model: [...(Emoji.shelf.length ? [{ id: -1, name: "Recent", icon: "clock" }] : []), ...Emoji.groups]
                    Rectangle {
                        id: tab
                        required property var modelData
                        readonly property bool here: !Emoji.query && win.seen === modelData.id
                        width: 41; height: 34; radius: 11
                        color: here ? Theme.on : tabHit.containsMouse ? Theme.hover : "transparent"
                        Accessible.role: Accessible.PageTab
                        Accessible.name: modelData.name
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Icon { anchors.centerIn: parent; name: tab.modelData.icon; size: 18; color: tab.here ? Theme.glyph : Theme.dim }
                        MouseArea { id: tabHit; anchors.fill: parent; hoverEnabled: true; onClicked: win.jump(tab.modelData.id) }
                    }
                }
            }

            // ---------------------------------------------------- emoji
            ListView {
                id: list
                anchors { left: parent.left; leftMargin: 16; right: parent.right; rightMargin: 16; top: tabs.bottom; topMargin: 6; bottom: foot.top }
                clip: true
                interactive: false
                onContentYChanged: win.under = null
                cacheBuffer: 500
                reuseItems: true
                model: win.rows
                SmoothWheel { id: glider; list: list; step: 138 }
                delegate: Item {
                    id: line
                    required property var modelData
                    required property int index
                    width: list.width; height: modelData.title ? 32 : root.cell
                    Text { visible: line.modelData.title !== ""; x: 6; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 2; text: line.modelData.title; color: Theme.copper; font { family: Theme.font; pixelSize: 13; weight: Font.Medium } }
                    Repeater {
                        model: line.modelData.items
                        Rectangle {
                            id: one
                            required property var modelData
                            required property int index
                            readonly property string text: Emoji.shown(modelData)
                            readonly property bool chosen: (win.marked || Emoji.query !== "") && !win.under && win.row === line.index && win.col === index
                            x: index * root.cell; width: root.cell; height: root.cell; radius: 13
                            color: chosen ? Theme.on : over.containsMouse ? Theme.active : "transparent"
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData.name
                            Text {
                                anchors.centerIn: parent
                                text: one.text
                                font { family: "Noto Color Emoji"; pixelSize: 27 }
                                scale: over.pressed ? 0.86 : over.containsMouse || one.chosen ? 1.14 : 1
                                Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                            }
                            MouseArea {
                                id: over
                                anchors.fill: parent; hoverEnabled: true
                                onPositionChanged: win.under = one.modelData
                                onExited: if (win.under === one.modelData) win.under = null
                                onClicked: { tones.shown = false; Emoji.pick(one.text); }
                            }
                        }
                    }
                }
            }
            Text {
                visible: Emoji.query.trim() !== "" && !win.rows.length
                anchors.centerIn: list
                text: "No emoji for that"
                color: Theme.dim
                font { family: Theme.font; pixelSize: 15 }
            }
            Text {
                id: foot
                anchors { left: parent.left; leftMargin: 22; right: parent.right; rightMargin: 22; bottom: parent.bottom }
                height: 40; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
                text: win.told?.name ? win.told.name[0].toUpperCase() + win.told.name.slice(1) : "Click or Enter to insert"
                color: win.told?.name ? Theme.ink : Theme.dim
                font { family: Theme.font; pixelSize: 14 }
            }

            // ------------------------------------------------ skin tones
            MouseArea { anchors.fill: parent; enabled: tones.shown; visible: enabled; onClicked: tones.shown = false }
            Rectangle {
                id: tones
                property bool shown: false
                function hand(t) { return "✋" + (t ? String.fromCodePoint(0x1f3fa + t) : ""); }
                anchors { right: skin.right; top: skin.bottom; topMargin: 6 }
                width: 6 * 42 + 12; height: 54; radius: 16
                color: "#322823"
                visible: opacity > 0
                opacity: shown ? 1 : 0
                scale: shown ? 1 : 0.9
                transformOrigin: Item.TopRight
                Behavior on opacity { NumberAnimation { duration: 120 } }
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                Connections { target: Emoji; function onOnChanged() { tones.shown = false; } }
                Row {
                    x: 6; anchors.verticalCenter: parent.verticalCenter
                    Repeater {
                        model: 6
                        Rectangle {
                            id: tone
                            required property int index
                            width: 42; height: 42; radius: 12
                            color: Emoji.tone === index ? Theme.on : toneHit.containsMouse ? Theme.active : "transparent"
                            Accessible.role: Accessible.Button
                            Accessible.name: ["Yellow", "Light", "Medium light", "Medium", "Medium dark", "Dark"][index]
                            Text { anchors.centerIn: parent; text: tones.hand(tone.index); font { family: "Noto Color Emoji"; pixelSize: 23 } }
                            MouseArea { id: toneHit; anchors.fill: parent; hoverEnabled: true; onClicked: { Emoji.setTone(tone.index); tones.shown = false; } }
                        }
                    }
                }
            }
        }
        function enter() { if (chosen) { Emoji.pick(Emoji.shown(chosen)); input.text = ""; } }
    }
}
