pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// The song that plays, from any app that tells the system about it: a site in the browser, a music player and so on.
Singleton {
    id: root
    property string on: ""          // the screen that shows the panel, or empty
    onOnChanged: if (on) Panels.only(this)

    property var last: null
    // playerctld only repeats what another player says.
    readonly property var all: Mpris.players.values.filter(p => p.trackTitle && !p.dbusName.endsWith(".playerctld"))
    // The one that plays. When all are paused, the one that played last.
    readonly property var player: all.find(p => p.isPlaying && p === last) ?? all.find(p => p.isPlaying) ?? all.find(p => p === last) ?? all[0] ?? null
    onPlayerChanged: { Qt.callLater(() => last = player); if (!player) on = ""; }
    readonly property bool playing: player?.isPlaying ?? false
    // Away after a right click, or 10 minutes after the music stopped. Playing brings it back.
    property bool away: false
    onPlayingChanged: if (playing) away = false
    Timer { interval: 600000; running: root.player !== null && !root.playing && root.on === ""; onTriggered: root.away = true }
    readonly property bool shown: player !== null && !away

    readonly property string title: player?.trackTitle ?? ""
    readonly property string artist: player?.trackArtist ?? ""
    readonly property string art: player?.trackArtUrl ?? ""
    readonly property string app: player?.desktopEntry ? Apps.owner(player.desktopEntry) : ""
    readonly property real length: player?.lengthSupported && player.length < 86400 ? player.length : 0
    readonly property bool timed: length > 0 && (player?.positionSupported ?? false)
    // Players tell their position only when asked.
    Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: root.on !== "" && root.playing; onTriggered: root.player.positionChanged() }

    function toggle() { if (player?.canTogglePlaying) player.togglePlaying(); }
    function next() { if (player?.canGoNext) { way = 1; player.next(); } }
    function previous() { if (player?.canGoPrevious) { way = -1; player.previous(); } }

    // What played, so the buttons can name the song they go to. Players tell only the song of now, never their queue:
    // the next one is known after going back, or when the add-on in zen-next-song puts both behind the album's name.
    readonly property var queue: (player?.trackAlbum ?? "").split("\u2063")
    PersistentProperties { id: past; reloadableId: "songs-played"; property string from: ""; property string list: "[]"; property int at: -1 }     // a list itself does not survive a reload
    readonly property var songs: JSON.parse(past.list || "[]")
    property int way: 0             // the button that was pressed: 1 next, -1 back
    readonly property string song: title + (artist ? " - " + artist : "")
    readonly property string before: queue[1] || (songs[past.at - 1] ?? "")
    readonly property string after: queue[2] || (songs[past.at + 1] ?? "")
    onSongChanged: heard.restart()
    // Title and singer come one after the other: wait for both.
    Timer { id: heard; interval: 400; onTriggered: root.note() }
    function note() {
        if (!song) return;
        const from = player.dbusName, went = way;
        way = 0;
        if (past.from !== from) { past.from = from; keep([song], 0); return; }
        if (song === songs[past.at]) return;
        if (went !== 1 && song === songs[past.at - 1]) past.at--;
        else if (went !== -1 && song === songs[past.at + 1]) past.at++;
        else if (went === -1) keep([song, ...songs.slice(past.at)], 0);     // further back than we know
        else { const l = [...songs.slice(0, past.at + 1), song].slice(-50); keep(l, l.length - 1); }
    }
    function keep(list, at) { past.list = JSON.stringify(list); past.at = at; }
    function short(s) { return s.length > 60 ? s.slice(0, 59).trim() + "…" : s; }
    readonly property string tipBack: before ? "Back: " + short(before) : "Previous song"
    readonly property string tipPlay: playing ? "Pause" : "Play"
    readonly property string tipNext: after ? "Next: " + short(after) : "Next song"
    function seek(part) { if (player?.canSeek) player.position = part * length; }
    // To where it plays. A browser goes to the tab itself, and then names its window after it: look for the song there first.
    function open() {
        on = "";
        if (player?.canRaise) player.raise();
        arrive.restart();
    }
    Timer {
        id: arrive; interval: 250
        onTriggered: {
            const entry = (root.player?.desktopEntry ?? "").toLowerCase(), own = Apps.wins(root.app);
            const list = (own.length ? own : Niri.windows.filter(w => entry && w.app_id?.toLowerCase().split(".").includes(entry))).filter(w => w.title !== "Picture-in-Picture");
            const w = list.find(w => w.title?.includes(root.title)) ?? list.find(w => w.is_urgent) ?? list[0];
            if (w) Niri.show(w);
        }
    }
    function clock(s) { const m = Math.floor(s / 60); return m + ":" + String(Math.floor(s % 60)).padStart(2, "0"); }
    IpcHandler { target: "media"; function toggle(): void { root.on = root.on || !root.shown ? "" : Panels.here(); } }
}
