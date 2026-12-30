pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// WhatsApp's chats, for its menu and the number on its icon. apps/whatsapp/usercustomize.py answers.
Singleton {
    id: root
    readonly property bool linked: wire.connected
    property int waiting: 0         // chats with new messages, muted ones not counted
    property var list: []           // { id, name, unread, marked, muted, group }
    property bool fresh: false

    function say(what) { if (!wire.connected) return; wire.write(JSON.stringify(what) + "\n"); wire.flush(); }
    function ask() { fresh = false; say({ do: "list" }); }
    function open(id) { say({ do: "open", id: id }); front(); }
    function start() { say({ do: "new" }); front(); }
    // A hidden window comes back by itself; one that is open or minimized has to be shown.
    function front() { const w = Apps.wins("com.rtosta.zapzap")[0]; if (w) Niri.show(w); }

    Socket {
        id: wire
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/app/com.rtosta.zapzap/cu29.sock"
        connected: true
        onConnectedChanged: if (!connected) { root.waiting = 0; root.list = []; }
        parser: SplitParser { onRead: line => { try { const d = JSON.parse(line); if (d.waiting !== undefined) root.waiting = d.waiting; if (d.chats) { root.list = d.chats; root.fresh = true; } } catch (e) {} } }
    }
    // WhatsApp starts later than the desktop, and may be closed and opened again.
    Timer { interval: 5000; repeat: true; running: !wire.connected; onTriggered: wire.connected = true }
}
