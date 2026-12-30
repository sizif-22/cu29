pragma Singleton
// What the clock panel shows. day/day.py fetches it.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property string helper: Quickshell.env("HOME") + "/.local/share/cu29/day/day.py"
    property string on: ""                      // the screen that shows the panel, or empty

    property var weather: null
    property var prayers: ({})                  // "2026-12-29": { times: [5], hijri }
    property var events: []
    property string month: ""                   // the month those events are for
    property string mailState: ""               // "", none, again, refused, offline, ok
    property string address: ""
    property int unread: 0
    property var mails: []

    // Messages for the top right corner; Notices.qml shows them.
    signal wrote(var mails)
    signal prayerSoon(string name, string time)     // 10 minutes before
    signal prayerNow(string name, string time)      // at the time itself
    property real seen: -1                      // the newest mail already known; -1: not looked yet
    // What was already said, so a reload does not repeat it.
    PersistentProperties { id: told; reloadableId: "prayers-told"; property string soon: ""; property string now: ""; property string hidden: ""; property real last: 0 }
    property alias hidden: told.hidden          // the reminder that was clicked away
    function remind() {
        const n = nextPrayer;
        if (!n || n.left > 10) return;
        const id = key(now) + n.index;
        if (told.soon === id) return;
        told.soon = id;
        prayerSoon(names[n.index], n.times[n.index]);
    }
    onNextPrayerChanged: remind()
    // Stands on its own: hiding the reminder does not cancel it. After sleep it still comes, up to 10 minutes late.
    function call() {
        const times = prayers[key(now)]?.times ?? [];
        for (let i = 0; i < times.length; i++) {
            const [h, m] = times[i].split(":").map(Number), late = now.getHours() * 60 + now.getMinutes() - h * 60 - m, id = key(now) + i;
            if (late < 0 || late >= 10 || told.now === id) continue;
            told.now = id;
            prayerNow(names[i], times[i]);
        }
    }
    // A clock that ran ahead and is set back: what was said too early is said again at the right time.
    function watch() {
        const at = now.getTime(), back = at < told.last - 120000;
        told.last = at;
        if (!back) return;
        console.info("Clock set back: the prayers count again");
        told.soon = told.now = told.hidden = "";
        remind();
    }
    onNowChanged: { watch(); call(); }
    Component.onCompleted: watch()
    onPrayersChanged: call()

    // The month on show and the chosen day.
    property date shown: new Date()
    property date picked: new Date()
    readonly property date now: clock.date
    readonly property var english: Qt.locale("en_US")
    readonly property int weekStart: Qt.locale().firstDayOfWeek % 7      // 0 is Sunday. From the system's region (LC_TIME)

    function key(d) { return Qt.formatDate(d, "yyyy-MM-dd"); }
    function same(a, b) { return key(a) === key(b); }
    function turn(by) { shown = new Date(shown.getFullYear(), shown.getMonth() + by, 1); }
    function eventsOn(d) {
        const a = new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime(), b = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1).getTime();
        return events.filter(e => e.start < b && (e.end > a || e.start >= a));
    }
    readonly property var today: eventsOn(now)
    readonly property var upcoming: events.find(e => !e.allDay && e.start > now.getTime()) ?? null

    // The five prayers of today, and the one that comes next (tomorrow's Fajr after Isha).
    readonly property var names: ["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"]
    readonly property var nextPrayer: {
        for (let day = 0; day < 2; day++) {
            const d = new Date(now.getFullYear(), now.getMonth(), now.getDate() + day), got = prayers[key(d)];
            if (!got) return null;
            for (let i = 0; i < 5; i++) {
                const [h, m] = got.times[i].split(":").map(Number), at = new Date(d.getFullYear(), d.getMonth(), d.getDate(), h, m);
                const left = Math.ceil((at - now) / 60000);
                if (left > 0) return { index: i, tomorrow: day === 1, left: left, times: got.times };
            }
        }
        return null;
    }
    // What the bar says about a prayer: 10 minutes before and 10 minutes from its time. Worked out from the clock, so it is right after a reload.
    readonly property var near: {
        const times = prayers[key(now)]?.times ?? [], clock = now.getHours() * 60 + now.getMinutes();
        for (let i = 0; i < times.length; i++) {
            const [h, m] = times[i].split(":").map(Number), left = h * 60 + m - clock;
            if (left > -10 && left <= 10) return { id: key(now) + i + (left > 0 ? "soon" : "now"), name: names[i], now: left <= 0, left: left };
        }
        return null;
    }
    function span(minutes) {
        const h = Math.floor(minutes / 60), m = minutes % 60;
        return (h ? h + " h" : "") + (h && m ? " " : "") + (m || !h ? m + " min" : "");
    }

    function open(url) {
        on = "";
        Quickshell.execDetached(["xdg-open", url]);
        // The link becomes a tab in the browser window used last: bring that one here, also when it is minimized.
        const at = w => w.focus_timestamp ? w.focus_timestamp.secs + w.focus_timestamp.nanos / 1e9 : 0;
        const browser = Niri.windows.filter(w => w.app_id === "app.zen_browser.zen").sort((a, b) => at(b) - at(a))[0];
        if (browser) Niri.show(browser);
    }
    function connectGoogle() {
        on = "";
        waiting.left = 60;
        Quickshell.execDetached(["env", "XDG_CURRENT_DESKTOP=GNOME", "gnome-control-center", "online-accounts"]);
    }

    function fetchEvents(fresh) {
        if (events_.running) { events_.again = true; return; }
        events_.command = [helper, "events", Qt.formatDate(shown, "yyyy-MM")].concat(fresh ? ["--fresh"] : []);
        events_.running = true;
    }
    property real checked: 0
    onOnChanged: if (on) {
        Panels.only(this);
        shown = now; picked = now;
        if (Date.now() - checked > 60000) { checked = Date.now(); mail_.running = true; fetchEvents(true); }
        if (!weather) weather_.running = true;
        if (!nextPrayer) askPrayers();
    }
    onShownChanged: if (Qt.formatDate(shown, "yyyy-MM") !== month) fetchEvents(false)

    function askPrayers() { if (Prefs.prayers) prayers_.running = true; }
    Connections { target: Prefs; function onPrayersChanged() { if (Prefs.prayers) root.askPrayers(); else root.prayers = {}; }
        function onCityChanged() { newCity.restart(); } }
    // Another city: ask again, once an answer for the old one is in.
    Timer { id: newCity; interval: 300; onTriggered: { if (weather_.running || prayers_.running) { restart(); return; } root.prayers = {}; weather_.running = true; root.askPrayers(); } }

    function take(line) {
        let d;
        try { d = JSON.parse(line); } catch (e) { return; }
        if (d.kind === "weather") weather = d;
        else if (d.kind === "prayers") { if (Prefs.prayers) prayers = d.days; }
        else if (d.kind === "events") { events = d.events; month = d.month; if (d.trouble.length) console.warn("calendar:", d.trouble.join("; ")); }
        else if (d.kind === "mail") {
            if (d.state === "ok" && mailState !== "ok") { waiting.left = 0; fetchEvents(true); }
            if (d.address !== address) seen = -1;
            mailState = d.state; address = d.address;
            if (d.state === "ok") {
                // Mail that was already there at the first look is not news.
                const fresh = seen < 0 ? [] : d.mails.filter(m => m.uid > seen);
                seen = Math.max(seen, seen < 0 ? d.top : 0, ...d.mails.map(m => m.uid));
                if (fresh.length) wrote(fresh);
            }
            // A lost connection keeps the mails already on show.
            if (d.state !== "offline") { unread = d.unread; mails = d.mails; }
            if (d.why) console.warn("mail:", d.why);
        } else if (d.kind === "error") console.warn("day:", d.of, d.why);
    }
    component Ask: Process { stdout: SplitParser { onRead: line => root.take(line) } }
    Ask { id: weather_; command: [root.helper, "weather"] }
    Ask { id: prayers_; command: [root.helper, "prayers", Qt.formatDate(root.now, "yyyy-MM")] }
    Ask { id: mail_; command: [root.helper, "mail"] }
    Ask { id: watch_; command: [root.helper, "watch"]; running: true; onExited: again_.start() }
    Timer { id: again_; interval: 30000; onTriggered: watch_.running = true }
    Ask { id: events_; property bool again: false; onExited: if (again) { again = false; root.fetchEvents(false); } }

    Timer { interval: 1800000; running: true; repeat: true; onTriggered: { weather_.running = true; askPrayers(); } }
    Timer { interval: 300000; running: true; repeat: true; onTriggered: { mail_.running = true; root.fetchEvents(false); } }
    // No luck yet: try again.
    Timer { interval: 20000; running: !root.weather || (Prefs.prayers && !root.nextPrayer); repeat: true; onTriggered: { if (!root.weather) weather_.running = true; if (!root.nextPrayer) askPrayers(); } }
    // Just after login the network and the calendars need a moment.
    Timer { interval: 6000; running: true; onTriggered: { weather_.running = true; askPrayers(); mail_.running = true; root.fetchEvents(false); } }
    // While you sign in: look every 5 seconds, for 5 minutes at most.
    Timer { id: waiting; property int left: 0; interval: 5000; running: left > 0; repeat: true; onTriggered: { left--; mail_.running = true; } }

    SystemClock { id: clock; precision: SystemClock.Minutes }
    IpcHandler {
        target: "day"
        function toggle(): void { root.on = root.on ? "" : (Niri.workspaces.find(w => w.is_focused)?.output ?? ""); }
        function connect(): void { root.connectGoogle(); }
        function refresh(): void { mail_.running = true; root.fetchEvents(true); weather_.running = true; }
        function state(): string { return JSON.stringify({ near: root.near, weather: !!root.weather, prayers: Object.keys(root.prayers).length, events: root.events.length, mail: root.mailState, unread: root.unread }); }
    }
}
