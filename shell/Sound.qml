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
    readonly property var outputs: nodes.filter(n => n.isSink && !n.isStream && n !== filter && usable(n, speaker))
    readonly property var inputs: nodes.filter(n => !n.isSink && !n.isStream && usable(n, mic))
    readonly property var players: nodes.filter(n => n.isStream && n.type === PwNodeType.AudioOutStream && !ours(n))
    // The inside of our filters (sound/cu29-sound.conf) is not an app.
    function ours(n) { return n.name.startsWith("cu29."); }
    // Our own level meter listens too; it does not count.
    readonly property var listeners: [...new Set(nodes.filter(n => n.isStream && n.type === PwNodeType.AudioInStream && !ours(n)).map(app).filter(a => a && !/quickshell/i.test(a)))]
    PwObjectTracker { objects: root.on ? root.nodes : [root.speaker, root.mic, root.builtIn] }

    // The laptop's speaker goes when headphones come, but our "Fuller speakers" stays, and would play for nobody.
    // WirePlumber takes the last choice that is there, so the headphones are named after it: they win while they are in.
    // Both names come from settings.json.
    readonly property bool hasSpeaker: Prefs.speakers !== "" && nodes.some(n => n.name === Prefs.speakers)
    function useSpeaker(n) {
        if (n.name !== "cu29.speakers") { Pipewire.preferredDefaultAudioSink = n; return; }
        Quickshell.execDetached(["sh", "-c", 'for n; do pw-metadata 0 default.configured.audio.sink "{\\"name\\":\\"$n\\"}" Spa:String:JSON; done', "sh", n.name, ...(Prefs.headphones ? [Prefs.headphones] : [])]);
    }
    // Louder sound: a filter that lifts quiet sound by itself (sound/make_louder.py). WirePlumber puts it before the speaker
    // in use while its service runs, so on and off is the service, and it stays that way after a restart.
    readonly property var filter: nodes.find(n => n.name === "cu29.louder") ?? null
    property bool louder: filter !== null
    function setLouder(yes) {
        louder = yes;               // at once; the filter itself comes a moment later
        settle.restart();
        const unit = Quickshell.env("HOME") + "/.local/share/cu29/sound/cu29-louder.service";
        Quickshell.execDetached(yes ? ["systemctl", "--user", "enable", "--now", unit] : ["systemctl", "--user", "disable", "--now", "cu29-louder.service"]);
    }
    Timer { id: settle; interval: 4000; onTriggered: root.louder = Qt.binding(() => root.filter !== null) }
    // The volume comes after the filter. Over 100% it would push the peaks out of range, so they leave the filter that much lower.
    readonly property var builtIn: nodes.find(n => n.name === Prefs.speakers) ?? null
    function times(n) { return Math.pow(n?.audio?.volume ?? 1, 3); }
    readonly property real top: 0.97 / Math.max(1, times(speaker) * (speaker?.name === "cu29.speakers" ? times(builtIn) : 1))
    // The clear microphone takes away what the speaker plays, so it has to hear it after the filter: it is sent to the speaker by name.
    readonly property var echo: nodes.find(n => n.name === "cu29.mic.heard") ?? null
    readonly property string heardAt: !echo ? "" : echo.id + " " + (filter && speaker ? speaker.name : "-1")
    onTopChanged: tune.restart()
    onFilterChanged: tune.restart()
    onHeardAtChanged: if (echo) Quickshell.execDetached(["pw-metadata", echo.id, "target.object", filter && speaker ? speaker.name : "-1"])
    Timer { id: tune; interval: 50; onTriggered: if (root.filter) Quickshell.execDetached(["pw-cli", "set-param", root.filter.id, "Props", '{ params = [ "top:Mult" ' + root.top.toFixed(4) + ' ] }']) }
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
    IpcHandler { target: "sound"; function toggle(): void { root.on = root.on ? "" : Panels.here(); } function louder(): void { root.setLouder(!root.louder); } }
}
