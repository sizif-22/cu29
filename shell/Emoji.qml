pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Super + . : pick an emoji and it goes into the window in front. The list and the typing are in emoji/.
Singleton {
    id: root
    readonly property string folder: Quickshell.env("HOME") + "/.local/share/cu29/emoji/"
    property string on: ""              // the screen that shows the panel, or empty
    property bool typing: false         // the panel lets go of the keyboard
    property point place: Qt.point(-1, -1)      // where the panel was dragged to
    property string query: ""
    property int tone: 0                // 0 yellow, then 1 light to 5 dark
    property var used: []               // newest first, as they were typed
    property var shelf: []              // the same, as shown: it does not change while the panel is open
    property bool wanted: false
    property var all: []                // { text, tones, name, words, group }
    readonly property var groups: [
        { id: 0, name: "Smileys", icon: "smile" }, { id: 1, name: "People", icon: "hand" }, { id: 3, name: "Animals and nature", icon: "leaf" },
        { id: 4, name: "Food and drink", icon: "cup" }, { id: 5, name: "Travel and places", icon: "car" }, { id: 6, name: "Activities", icon: "ball" },
        { id: 7, name: "Objects", icon: "bulb" }, { id: 8, name: "Symbols", icon: "heart" }, { id: 9, name: "Flags", icon: "flag" }]

    onOnChanged: if (on) { Panels.only(this); Apps.open = false; wanted = true; shelf = used; } else { query = ""; }
    function toggle() { on = on ? "" : Panels.here(); }

    readonly property string light: "\u{1f3fb}"
    // The emoji in the chosen skin tone.
    function shown(e) { return e.tones ? e.text.split(light).join(tone ? String.fromCodePoint(0x1f3fa + tone) : e.tones === 2 ? "\ufe0f" : "") : e.text; }
    // What people type for a search: any case, Arabic without marks and with one form of alef, yeh and teh.
    function plain(text) { return text.toLowerCase().replace(/[\u064b-\u0652\u0640]/g, "").replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه").trim(); }
    // Every word has to start a word of the emoji. Whole words and names come first.
    function find(text) {
        const ask = plain(text).split(/\s+/).filter(w => w);
        if (!ask.length) return [];
        const out = [];
        all.forEach((e, i) => {
            let score = 0;
            for (const w of ask) {
                const at = (" " + e.words).indexOf(" " + w);
                if (at < 0) return;
                score += (" " + e.words + " ").includes(" " + w + " ") ? 0 : 2;
                if (!(" " + e.name).includes(" " + w)) score += 1; else if ((" " + e.name + " ").endsWith(" " + w + " ") && e.name.split(" ").length < 3) score -= 1;
            }
            out.push([score, i, e]);
        });
        return out.sort((a, b) => a[0] - b[0] || a[1] - b[1]).slice(0, 180).map(x => x[2]);
    }

    function pick(text) {
        used = [text, ...used.filter(t => t !== text)].slice(0, 27);
        keep();
        const ws = Niri.workspaces.find(w => w.is_focused);
        if (ws?.active_window_id == null) {
            Quickshell.execDetached(["wl-copy", "--", text]);
            Island.push({ title: "Emoji copied", body: "No window is open to type it in", glyph: "smile", seconds: 3 });
            return;
        }
        line = [...line, text];
        typing = true;
        if (!hand.running && !settle.running) settle.start();
    }
    property var line: []               // picked, waiting to be typed
    // The window needs a moment to get the keyboard back.
    Timer { id: settle; interval: 90; onTriggered: root.next() }
    function next() {
        if (!line.length) { typing = false; return; }
        const text = line[0]; line = line.slice(1);
        const front = Niri.windows.find(w => w.id === Niri.workspaces.find(w => w.is_focused)?.active_window_id);
        hand.command = [folder + "type.py", text, String(front?.pid ?? 0)]; hand.running = true;
    }
    Process { id: hand; onExited: root.next() }

    function setTone(t) { tone = t; keep(); }
    function keep() { kept.seen = true; kept.setText(JSON.stringify({ tone: tone, used: used, place: [place.x, place.y] })); }
    FileView { id: kept; path: Quickshell.statePath("emoji.json"); printErrors: false; property bool seen: false; onLoaded: { if (seen) return; seen = true; try { const d = JSON.parse(text()); root.tone = d.tone; root.used = d.used; if (d.place) root.place = Qt.point(d.place[0], d.place[1]); } catch (e) {} } }
    // Read when the panel opens for the first time.
    FileView { id: book; path: root.wanted ? root.folder + "list.json" : ""; onLoaded: root.all = JSON.parse(text()).map(e => ({ text: e[0], tones: e[1], name: e[2], words: e[3], group: e[4] })) }

    IpcHandler { target: "emoji"; function toggle(): void { root.toggle(); } }
}
