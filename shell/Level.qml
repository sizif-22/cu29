pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Volume, microphone, brightness and the typing language. When one changes, the island hides the bar and shows it for a moment.
Singleton {
    id: root
    property bool active: false
    property string screen: ""
    property string kind: "sound"           // sound, mic, light or keys
    signal nudge                            // a key was pressed, also when nothing could change
    readonly property var audio: kind === "mic" ? Sound.mic?.audio ?? null : Sound.speaker?.audio ?? null
    readonly property bool off: (kind === "sound" || kind === "mic") && (audio?.muted ?? true)
    readonly property real most: kind === "sound" ? Sound.most : 1
    readonly property real value: kind === "light" ? Menu.brightness : Math.max(0, Math.min(most, audio?.volume ?? 0))

    function show(what) {
        kind = what;
        if (!active) screen = Panels.here();
        active = true;
        rest.restart();
        nudge();
    }
    function turn(by) {                     // the wheel, while it shows
        if (kind === "keys") return;
        if (kind === "light") Menu.setBrightness(value + by); else if (audio) audio.volume = Math.max(0, Math.min(most, value + by));
        rest.restart();
    }
    Timer { id: rest; interval: 1400; onTriggered: root.active = false }

    // Changes made by anything: keys, headphone buttons, the wheel on the bar. The open panels show their own sliders.
    readonly property string speaker: Sound.speaker?.name + " " + (Sound.speaker?.audio?.volume.toFixed(3) ?? "") + " " + (Sound.speaker?.audio?.muted ?? "")
    readonly property string mic: Sound.mic?.name + " " + (Sound.mic?.audio?.muted ?? "")
    property string speakerWas: ""
    property string micWas: ""
    // The same device with another value. A new device is not a change.
    function changed(was, now) { return awake.done && was.split(" ")[0] === now.split(" ")[0] && !now.endsWith(" ") && !was.endsWith(" ") && Sound.on === "" && Menu.on === ""; }
    onSpeakerChanged: { if (changed(speakerWas, speaker)) show("sound"); speakerWas = speaker; }
    onMicChanged: { if (changed(micWas, mic)) show("mic"); micWas = mic; }
    Timer { id: awake; property bool done: false; interval: 3000; running: true; onTriggered: done = true }

    IpcHandler { target: "level"; function changed(kind: string): void { if (kind === "light") Menu.readBrightness(); root.show(kind); } }
}
