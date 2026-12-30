pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// State and actions behind the sound panel.
Singleton {
    id: root
    property string on: ""          // the screen that shows the panel, or empty
    onOnChanged: if (on) { Panels.only(this); ports.running = true; }

    readonly property var speaker: Pipewire.defaultAudioSink
    readonly property real most: 1.5     // the loudest the speaker goes; the key in niri/config.kdl has the same limit
    readonly property var mic: Pipewire.defaultAudioSource
    readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio)
    readonly property var outputs: nodes.filter(n => n.isSink && !n.isStream && usable(n, speaker))
    readonly property var inputs: nodes.filter(n => !n.isSink && !n.isStream && usable(n, mic))
    readonly property var players: nodes.filter(n => n.isStream && n.type === PwNodeType.AudioOutStream && !ours(n))
    // The inside of our filters (sound/cu29-sound.conf) is not an app.
    function ours(n) { return n.name.startsWith("cu29."); }
    // Our own level meter listens too; it does not count.
    readonly property var listeners: [...new Set(nodes.filter(n => n.isStream && n.type === PwNodeType.AudioInStream && !ours(n)).map(app).filter(a => a && !/quickshell/i.test(a)))]
    PwObjectTracker { objects: root.on ? root.nodes : [root.speaker, root.mic] }

    // The laptop's speaker goes when headphones come, but our "Fuller speakers" stays, and would play for nobody.
    // WirePlumber takes the last choice that is there, so the headphones are named after it: they win while they are in.
    // Both names come from settings.json.
    readonly property bool hasSpeaker: Prefs.speakers !== "" && nodes.some(n => n.name === Prefs.speakers)
    function useSpeaker(n) {
        if (n.name !== "cu29.speakers") { Pipewire.preferredDefaultAudioSink = n; return; }
        Quickshell.execDetached(["sh", "-c", 'for n; do pw-metadata 0 default.configured.audio.sink "{\\"name\\":\\"$n\\"}" Spa:String:JSON; done', "sh", n.name, ...(Prefs.headphones ? [Prefs.headphones] : [])]);
    }
    function useMic(n) { Pipewire.preferredDefaultAudioSource = n; }
    function app(n) { return n.properties["application.name"] || n.properties["application.process.binary"] || n.description || n.name; }
    function playing(n) { const t = n.properties["media.name"] ?? ""; return /^(audiostream|playback|audio stream|.*output)?$/i.test(t) || t === app(n) ? "" : t; }

    // Which sockets have nothing plugged in, and short names. PipeWire's node list does not say.
    property var known: ({})
    function usable(n, current) { return n === current || (!known[n.name]?.empty && (n.name !== "cu29.speakers" || hasSpeaker)); }
    function label(n) { return known[n?.name]?.label || n?.description || n?.name || ""; }
    function read(text) {
        const all = {};
        for (const d of JSON.parse(text)) {
            const p = d.properties ?? {}, builtIn = d.name.includes(".pci-");
            all[d.name] = {
                empty: d.ports?.length > 0 && d.ports.every(x => x.availability === "not available"),
                label: ((builtIn && p["device.profile.description"]) || d.description || "").replace(/ \((Stereo|Mono)\)$/, "").replace(/ Output$/, "").replace("HDMI / DisplayPort", "Screen (HDMI)")
            };
        }
        if (JSON.stringify(all) !== JSON.stringify(known)) known = all;
    }
    Process {
        id: ports
        command: ["sh", "-c", 'pactl -f json list sinks; echo; pactl -f json list sources']
        stdout: StdioCollector { onStreamFinished: { try { const [a, b] = text.trim().split(/\n+/); root.read(JSON.stringify(JSON.parse(a).concat(JSON.parse(b)))); } catch (e) {} } }
    }
    Timer { interval: 2500; repeat: true; running: root.on !== ""; onTriggered: ports.running = true }

    // How loud the microphone hears you. Listens only while the panel is open.
    PwNodePeakMonitor { id: meter; node: root.mic; enabled: root.on !== "" && root.mic !== null && !(root.mic.audio?.muted ?? true) }
    readonly property real heard: meter.enabled ? Math.min(1, Math.sqrt(meter.peak)) : 0
    IpcHandler { target: "sound"; function toggle(): void { root.on = root.on ? "" : Panels.here(); } }
}
