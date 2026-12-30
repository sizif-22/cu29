pragma Singleton
import QtQuick
import Quickshell

// What the island shows. Messages wait in line; the first one is on screen.
// A message: { title, body, note, glyph, initials, tint, image, minutes, unit, seconds, stays, sound, buttons: [{ text, run }], open, close, expired }
Singleton {
    id: root
    property var queue: []
    readonly property var current: queue[0] ?? null
    property string screen: ""
    property bool held: false           // the pointer is on it: it waits
    readonly property real pace: 1      // larger is slower, to look at the animation
    property int count: 0
    property real rang: 0
    property string last: ""

    function push(message) {
        message.key = ++count;
        if (!queue.length) screen = Niri.workspaces.find(w => w.is_focused)?.output ?? Quickshell.screens[0]?.name ?? "";
        queue = [...queue, message];
        ring(message.sound);
        return message.key;
    }
    function change(key, parts) { queue = queue.map(m => m.key === key ? Object.assign({}, m, parts) : m); }
    function drop(key) { if (queue.some(m => m.key === key)) queue = queue.filter(m => m.key !== key); }
    function open(m) { drop(m.key); if (m.open) m.open(); }
    function close(m) { drop(m.key); if (m.close) m.close(); }
    function ring(sound) {
        // Several at once make one sound.
        if (!sound || (sound === last && Date.now() - rang < 1500)) return;
        last = sound;
        rang = Date.now();
        Quickshell.execDetached(["pw-play", Quickshell.shellPath("sounds/" + sound + ".wav")]);
    }

    Timer {
        // Shorter while others wait. One that stays goes to the back of the line.
        interval: root.queue.length > 1 ? 3000 : (root.current?.seconds ?? 6) * 1000
        running: root.current !== null && !root.held && !(root.current.stays && root.queue.length < 2)
        property int key: root.current?.key ?? 0
        onKeyChanged: if (running) restart()
        onTriggered: {
            const m = root.current;
            if (m.stays) { root.queue = [...root.queue.slice(1), m]; return; }
            root.drop(m.key);
            if (m.expired) m.expired();
        }
    }
}
