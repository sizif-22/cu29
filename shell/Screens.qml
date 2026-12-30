pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Two screens: the laptop's own and one more. What you choose for a screen is remembered for the next time it is connected.
Singleton {
    id: root
    property string on: ""              // the screen that shows the panel, or empty
    property var list: []
    property bool known: false
    readonly property var own: list.find(s => s.own) ?? null
    readonly property var other: list.find(s => !s.own) ?? null
    property var memory: ({})           // by screen: { way, side, scale }
    readonly property var kept: Object.assign({ way: "extend", side: "right", scale: 1 }, memory[other?.key] ?? {})
    readonly property string way: !other ? "first" : own && !own.on ? "second" : !other.on ? "first" : kept.way === "mirror" ? "mirror" : "extend"
    readonly property string mirror: way === "mirror" && own?.on ? other.id : ""      // Mirror.qml fills this one
    readonly property var ways: [{ id: "first", name: "Laptop only" }, { id: "mirror", name: "Same on both" }, { id: "extend", name: "Side by side" }, { id: "second", name: "Second only" }]
    property int mark: 0                // the way the keys stand on
    property int note: 0

    onOnChanged: { wait.stop(); if (on) { Panels.only(this); mark = ways.findIndex(w => w.id === way); look(); } }
    function look() { run([]); }
    function run(args) { if (tell.running) { tell.next = args; return; } tell.command = [Quickshell.env("HOME") + "/.local/share/cu29/screens/screens.py", ...args]; tell.running = true; }
    Process {
        id: tell
        property var next: null
        stdout: StdioCollector { onStreamFinished: { try { root.list = JSON.parse(text); root.known = true; } catch (e) {} } }
        onExited: { root.met(); if (next) { const n = next; next = null; root.run(n); } }
    }

    function choose(way, parts) {
        wait.stop();
        if (!other) return;
        const before = Object.assign({}, kept, { way: root.way }), now = Object.assign({}, kept, { way: way }, parts ?? {});
        put(now);
        // Only the second screen: if you cannot see it, everything comes back by itself.
        if (way === "second" && before.way !== "second") ask.back = before;
        if (way === "second" && before.way !== "second") ask.restart();
    }
    function put(now) {
        memory = Object.assign({}, memory, { [other.key]: now });
        file.setText(JSON.stringify(memory));
        mark = ways.findIndex(w => w.id === now.way);
        run(now.way === "extend" ? ["extend", now.side, String(now.scale)] : [now.way]);
    }
    Timer { id: ask; property var back: null; interval: 1500; onTriggered: root.note = Island.push({ title: "Keep only this screen?", body: "Otherwise the laptop's screen comes back", glyph: "desk", seconds: 14, buttons: [{ text: "Keep", run: () => Island.drop(root.note) }], open: () => {}, close: () => {}, expired: () => { if (root.other && root.way === "second") root.put(ask.back); } }) }

    // A screen was connected or taken away.
    property string last: "\n"
    function met() {
        const key = other?.key ?? "", start = last === "\n";
        if (!known) return;
        if (key !== last) {
            last = key;
            if (key) {
                put(kept);
                if (!start) Island.push({ title: other.name, body: ways.find(w => w.id === kept.way).name + ". Super + P to change", glyph: "desk", seconds: 6, open: () => root.on = Panels.here(), buttons: [{ text: "Change", run: () => root.on = Panels.here() }] });
                return;
            }
        }
        // Never without any screen.
        if (!other && own && !own.on) run(["first"]);
    }
    Connections { target: Quickshell; function onScreensChanged() { soon.restart(); } }
    Timer { id: soon; interval: 400; running: true; onTriggered: root.look() }
    Timer { interval: 3000; repeat: true; running: root.own !== null && !root.own.on; onTriggered: root.look() }
    FileView { id: file; path: Quickshell.statePath("screens.json"); printErrors: false; blockLoading: true; Component.onCompleted: { try { root.memory = JSON.parse(text()); } catch (e) {} } }

    // The key opens the panel; more presses walk through the ways, and it follows when you stop.
    function press() {
        if (!on) { on = Panels.here(); return; }
        if (!other) { look(); return; }
        mark = (mark + 1) % ways.length;
        wait.restart();
    }
    Timer { id: wait; interval: 1100; onTriggered: if (root.on && root.ways[root.mark].id !== root.way) root.choose(root.ways[root.mark].id) }
    IpcHandler { target: "screens"; function press(): void { root.press(); } }
}
