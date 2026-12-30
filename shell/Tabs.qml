pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The tabs in the top bar. Each one is a niri workspace with a fixed id and a name you can change.
// They live in niri/tabs.kdl, which niri reads by itself when it changes.
Singleton {
    id: root
    property string on: ""          // the screen that shows the panel, or empty
    property var list: [{ id: "main", label: "Main" }, { id: "code", label: "Code" }, { id: "files", label: "Files" }]
    readonly property int most: 7
    readonly property int shown: 3      // so many are in the top bar; the others have their keys
    property string fresh: ""       // just added: its name is being typed

    onOnChanged: if (on) Panels.only(this); else fresh = "";

    // The bar of each screen tells where its tabs are. The window manager reads this while an app is dragged.
    property var spots: ({})
    function place(screen, text) { spots = Object.assign({}, spots, { [screen]: text }); note.restart(); }
    Timer { id: note; interval: 60; onTriggered: places.setText(Object.values(root.spots).join("")) }
    FileView { id: places; path: Quickshell.env("XDG_RUNTIME_DIR") + "/cu29-tabs"; printErrors: false }

    function label(id) { return list.find(t => t.id === id)?.label ?? id; }
    // One line, no characters the settings file would trip over.
    function clean(text) { return text.replace(/[\u0000-\u001f\u007f-\u009f\u2028\u2029\u200e\u200f\u202a-\u202e\u2066-\u2069\ufeff]/g, " ").trim().slice(0, 18); }
    function windows(id) { const ws = Niri.workspaces.find(w => w.name === id); return ws ? Niri.windows.filter(w => w.workspace_id === ws.id) : []; }

    function rename(id, text) { const to = clean(text); if (to && to !== label(id)) save(list.map(t => t.id === id ? { id: id, label: to } : t)); }
    function add() {
        if (list.length >= most) return;
        let n = 1; while (list.some(t => t.id === "tab" + n)) n++;
        fresh = "tab" + n;
        save([...list, { id: fresh, label: "Tab " + (list.length + 1) }]);
    }
    // A new tab with this name, or nothing when the bar is full.
    function named(text) {
        if (list.length >= most) return "";
        let n = 1; while (list.some(t => t.id === "tab" + n)) n++;
        save([...list, { id: "tab" + n, label: clean(text) || "Tab " + (list.length + 1) }]);
        return "tab" + n;
    }
    function move(id, by) {
        const l = [...list], i = l.findIndex(t => t.id === id), to = i + by;
        if (i < 0 || to < 0 || to >= l.length) return;
        l.splice(to, 0, l.splice(i, 1)[0]);
        save(l);
    }
    // Its windows go to the tab beside it, never away.
    function remove(id) {
        if (list.length < 2) return;
        const i = list.findIndex(t => t.id === id); if (i < 0) return;
        const beside = list[i > 0 ? i - 1 : 1].id, act = [];
        for (const w of windows(id)) act.push(["move-window-to-workspace", "--window-id", String(w.id), "--focus", "false", beside]);
        if (Niri.workspaces.some(w => w.name === id && w.is_active)) act.push(["focus-workspace", beside]);
        const rest = list.filter(t => t.id !== id);
        steps.then(act, () => save(rest));
    }

    function save(l) {
        list = l;
        const keys = l.map((t, i) => `    Mod+${i + 1} hotkey-overlay-title=${JSON.stringify("Tab " + (i + 1))} { focus-workspace "${t.id}"; }\n    Mod+Shift+${i + 1} { move-column-to-workspace "${t.id}"; }\n`).join("");
        file.setText("// The tabs in the top bar and their keys. Written by the tabs panel (shell/Tabs.qml): change them there.\n"
            + "// tabs " + JSON.stringify(l) + "\n" + l.map(t => `workspace "${t.id}"\n`).join("")
            + "// Minimized windows wait here, out of sight. Click their app in the dock to bring them back.\nworkspace \"minimized\"\n\nbinds {\n" + keys + "}\n");
        order.restart();
    }
    // niri keeps the order it had: put them in line once it has read the file.
    Timer { id: order; interval: 500; onTriggered: steps.then([...root.list.map(t => t.id), Niri.parking].map((id, i) => ["move-workspace-to-index", "--reference", id, String(i + 1)])) }

    // One niri action after the other.
    Process {
        id: steps
        property var left: []
        property var after: null
        function then(list, last) { left = [...left, ...list]; if (last) after = last; if (!running) go(); }
        function go() {
            if (left.length) { const a = left[0]; left = left.slice(1); command = ["niri", "msg", "action", ...a]; running = true; }
            else if (after) { const f = after; after = null; f(); }
        }
        onExited: go()
    }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/niri/tabs.kdl"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { const m = text().match(/^\/\/ tabs (\[.*\])$/m); try { const l = JSON.parse(m[1]); if (l.length) root.list = l; } catch (e) {} }
    }
    IpcHandler {
        target: "tabs"
        function toggle(): void { root.on = root.on ? "" : Panels.here(); }
        // Super + Ctrl + Down. Below the last tab are the minimized windows: the app stops above them.
        function carryDown(): void {
            const w = Niri.workspaces.find(w => w.is_focused), below = Niri.workspaces.find(b => b.output === w?.output && b.idx === w.idx + 1);
            Quickshell.execDetached(["niri", "msg", "action", !below || below.id === Niri.parkingId ? "move-window-down" : "move-window-down-or-to-workspace-down"]);
        }
    }
}
