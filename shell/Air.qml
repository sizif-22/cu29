pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Airplane mode: every radio of the laptop off. On many laptops the kernel turns the radios itself when the key is
// pressed, sometimes only Wi-Fi. This follows what happened, and makes the others do the same.
Singleton {
    id: root
    property var radios: ({})           // by number: { type, off }. 1 is Wi-Fi, 2 is Bluetooth
    readonly property var both: Object.values(radios).filter(r => r.type === 1 || r.type === 2)
    readonly property bool on: both.length > 0 && both.every(r => r.off)
    property bool was: false            // what the island said last
    property real changed: 0
    property bool blue: true            // Bluetooth was in use before
    property int note: 0

    function toggle() { set(!on); }
    function set(yes) {
        if (yes && !on) blue = both.some(r => r.type === 2 && !r.off);
        const what = yes ? "rfkill block wlan; rfkill block bluetooth" : "rfkill unblock wlan" + (blue ? "; rfkill unblock bluetooth" : "");
        Quickshell.execDetached(["sh", "-c", what]);
    }
    Process {
        id: listen
        running: true
        command: ["rfkill", "event"]
        stdout: SplitParser { onRead: line => {
            const m = line.match(/idx (\d+) type (\d+) op (\d+) soft (\d) hard (\d)/);
            if (!m) return;
            const next = Object.assign({}, root.radios), off = m[4] === "1" || m[5] === "1";
            if (m[3] === "1") delete next[m[1]]; else { if (next[m[1]] && next[m[1]].off !== off) root.changed = Date.now(); next[m[1]] = { type: Number(m[2]), off: off }; }
            root.radios = next;
            calm.restart();
        } }
        onExited: again.start()
    }
    Timer { id: again; interval: 5000; onTriggered: listen.running = true }
    // Several radios change one after the other: speak once.
    Timer {
        id: calm
        property bool first: true
        interval: 250
        onTriggered: {
            if (first) { first = false; root.was = root.on; return; }
            if (root.on === root.was) return;
            root.was = root.on;
            Island.drop(root.note);
            root.note = Island.push(root.on ? { title: "Airplane mode is on", body: "Wi-Fi and Bluetooth are off", glyph: "plane", seconds: 3 } : { title: "Airplane mode is off", body: root.blue ? "Wi-Fi and Bluetooth are back" : "Wi-Fi is back", glyph: "plane", seconds: 3 });
        }
    }
    Timer {
        id: key
        interval: 300
        onTriggered: if (Date.now() - root.changed < 900) root.set(root.both.some(r => r.type === 1 && r.off)); else root.toggle();
    }
    IpcHandler {
        target: "air"
        function pressed(): void { key.restart(); }
        function toggle(): void { root.toggle(); }
    }
}
