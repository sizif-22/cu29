pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Apps whose notifications are paused: they make no sound and no island until the time is up.
Singleton {
    id: root
    property var until: ({})        // app: the time in ms, or 0 until you resume it
    property var missed: ({})       // app: how many came meanwhile
    property var talkers: ["slack", "com.rtosta.zapzap", "com.discordapp.Discord", "com.anthropic.Claude"]
    function talks(id) { return talkers.includes(id); }
    function off(id) { return until[id] !== undefined; }
    function note(id) { return until[id] ? "until " + Qt.formatTime(new Date(until[id]), "HH:mm") : "paused"; }

    function pause(id, minutes) {
        set(id, minutes ? Date.now() + minutes * 60000 : 0);
        if (id === "slack") Slack.pause(minutes);
        Island.push({ title: Apps.info(id).name + " is quiet", body: minutes ? "Notifications come back at " + Qt.formatTime(new Date(until[id]), "HH:mm") : "Until you resume it", glyph: "bellOff", seconds: 3 });
    }
    function resume(id) {
        const n = missed[id] ?? 0, m = Object.assign({}, missed);
        delete m[id]; missed = m;
        set(id);
        if (id === "slack") Slack.resume();
        Island.push({ title: Apps.info(id).name + " is back", body: n ? n + (n === 1 ? " notification" : " notifications") + " came in meanwhile" : "Nothing came in meanwhile", glyph: "bell", seconds: 5, open: () => Apps.activate(id) });
    }
    function set(id, to) { const u = Object.assign({}, until); if (to === undefined) delete u[id]; else u[id] = to; until = u; kept.seen = true; kept.setText(JSON.stringify(u)); }
    // A notification came in: false if it should stay silent.
    function lets(name) {
        const id = Apps.owner(name);
        if (!talkers.includes(id)) talkers = [...talkers, id];
        if (!off(id)) return true;
        missed = Object.assign({}, missed, { [id]: (missed[id] ?? 0) + 1 });
        return false;
    }
    Timer { interval: 5000; repeat: true; running: Object.values(root.until).some(t => t > 0); onTriggered: { for (const id in root.until) if (root.until[id] > 0 && root.until[id] <= Date.now()) root.resume(id); } }
    FileView { id: kept; path: Quickshell.statePath("quiet.json"); printErrors: false; property bool seen: false; onLoaded: { if (seen) return; seen = true; try { root.until = JSON.parse(text()); } catch (e) {} } }
}
