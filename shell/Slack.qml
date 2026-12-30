pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Off unless "slack" is true in settings.json. Active or away, and pausing for real, once Slack is connected. menu/slack.py talks to Slack.
Singleton {
    id: root
    readonly property string helper: Quickshell.env("HOME") + "/.local/share/cu29/menu/slack.py"
    property bool linked: false
    property bool away: false
    property string doing: ""

    function run(args) { if (ask.running) { ask.next = args; return; } doing = args[0]; ask.command = [helper, ...args]; ask.running = true; }
    function look() { if (Prefs.slack) run(["state"]); }
    function set(what) { run([what]); }
    function pause(minutes) { if (linked && minutes > 0) run(["pause", String(minutes)]); }
    function resume() { if (linked) run(["resume"]); }
    function connectIt() { Quickshell.execDetached(["foot", helper, "connect"]); }
    Process {
        id: ask
        property var next: null
        stdout: StdioCollector { onStreamFinished: {
            let d; try { d = JSON.parse(text); } catch (e) { return; }
            root.linked = d.linked;
            if (d.away !== undefined) root.away = d.manual;
            const set = root.doing === "away" || root.doing === "active";
            if (d.failed) { if (root.doing !== "state") Island.push({ title: "Slack did not change", body: d.failed === "offline" ? "No connection to Slack" : d.failed, glyph: "slack", seconds: 5 }); }
            else if (set) Island.push({ title: root.away ? "You are away" : "You are active", body: "Slack", glyph: "slack", seconds: 3 });
        } }
        onExited: if (next) { const n = next; next = null; root.run(n); }
    }
    Timer { interval: 9000; running: Prefs.slack; onTriggered: root.look() }
    Connections { target: Prefs; function onSlackChanged() { if (!Prefs.slack) root.linked = false; } }
}
