pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// What an app's right-click menu shows on top: recent folders, sessions, chats, its own actions.
// A section: { title, lines: [{ icon, text, note, count, pin, pinned, act | run | open }] }
Singleton {
    id: root
    readonly property string helper: Quickshell.env("HOME") + "/.local/share/cu29/menu/menu.py"
    readonly property string whatsapp: "com.rtosta.zapzap"
    property string app: ""
    property var got: []            // what the helper found
    property bool heard: false
    readonly property bool ready: heard && (app !== whatsapp || Chats.fresh || !Chats.linked)

    function ask(id) {
        app = id; got = []; heard = false;
        if (id === whatsapp) Chats.ask();
        if (id === "slack") Slack.look();
        start(["list", id]);
    }
    function pin(id, path) { start(["pin", id, path]); }
    function start(args) { if (find.running) { find.next = args; return; } find.command = [helper, ...args]; find.running = true; }
    Process {
        id: find
        property var next: null
        stdout: StdioCollector { onStreamFinished: { try { const d = JSON.parse(text); if (d.app === root.app) root.got = d.sections; } catch (e) {} } }
        onExited: { if (next) { const n = next; next = null; root.start(n); } else root.heard = true; }
    }

    function go(line) {
        if (line.act) line.act();
        else if (line.open) Quickshell.execDetached(["xdg-open", line.open]);
        else if (line.run) Quickshell.execDetached(line.run);
    }

    // The actions an app declares itself, like a new private window.
    function own(id) {
        const skip = { "profilemanager": 1 };
        return [...(DesktopEntries.byId(id)?.actions ?? [])].filter(a => !skip[a.id]).slice(0, 5)
            .map(a => ({ icon: /private|incognito/i.test(a.id) ? "eyeOff" : /chat/i.test(a.id) ? "chat" : /code/i.test(a.id) ? "code" : /window/i.test(a.id) ? "window" : "plus", text: a.name, act: () => a.execute() }));
    }
    readonly property var panels: [["wifi", "Wi-Fi"], ["bluetooth", "Bluetooth"], ["sound", "Sound"], ["display", "Displays", "desk"], ["power", "Power", "bolt"]]

    function sections(id) {
        const out = [];
        const add = (title, lines) => { if (lines.length) out.push({ title: title, lines: lines }); };
        if (id === whatsapp && Chats.linked) {
            const line = c => ({ icon: c.group ? "contact" : "user", text: c.name, count: c.unread || (c.marked ? "•" : ""), quiet: c.muted, act: () => Chats.open(c.id) });
            add("New messages", Chats.list.filter(c => c.unread || c.marked).map(line));
            add("Recent chats", Chats.list.filter(c => !c.unread && !c.marked).map(line));
            add("", [{ icon: "chat", text: "New chat", act: () => Chats.start() }]);
        }
        if (id === "slack" && Prefs.slack) add("", Slack.linked
            ? [Slack.away ? { icon: "done", text: "Set yourself active", act: () => Slack.set("active") } : { icon: "moon", text: "Set yourself away", act: () => Slack.set("away") }]
            : [{ icon: "link", text: "Connect to set active or away", act: () => Slack.connectIt() }]);
        if (id === "org.gnome.Calendar") add("Coming up", Day.events.filter(e => e.end > Day.now.getTime()).slice(0, 4).map(e => ({
            icon: "clock", text: e.title, note: (Day.same(new Date(e.start), Day.now) ? "" : Day.english.toString(new Date(e.start), "ddd d") + " ") + (e.allDay ? "all day" : Qt.formatTime(new Date(e.start), "HH:mm")), act: () => Apps.activate(id) })));
        if (id === "org.gnome.Settings") add("", panels.map(p => ({ icon: p[2] ?? p[0], text: p[1], run: ["env", "XDG_CURRENT_DESKTOP=GNOME", "gnome-control-center", p[0]] })));
        for (const s of id === app ? got : []) add(s.title, s.lines);
        add("", own(id));
        return out;
    }
}
