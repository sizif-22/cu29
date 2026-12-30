pragma Singleton
// Which icon each app gets, and how to open it. Shared by the dock and the all-apps screen.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property bool open: false
    onOpenChanged: menu = null
    property string query: ""

    // What the dock starts with, as far as it is installed. id: the .desktop name.
    readonly property var first: [
        { name: "Browser", icon: "zen", id: "app.zen_browser.zen" },
        { name: "Firefox", icon: "firefox", id: "org.mozilla.firefox" },
        { name: "RustyFiles", icon: "rustyfiles", id: "com.rustyfiles.linux" },
        { name: "Files", icon: "files", id: "org.gnome.Nautilus" },
        { name: "Terminal", icon: "term", id: "foot" },
        { name: "RSCode", icon: "rscode", id: "com.rokartur.rscode" },
        { name: "Sheets", icon: "loCalc", id: "libreoffice-calc" },
        { name: "Writer", icon: "loWriter", id: "libreoffice-writer" },
        { name: "Calendar", icon: "cal", id: "org.gnome.Calendar" },
        { name: "Music", icon: "music", id: "org.gnome.Decibels" },
        { name: "Settings", icon: "gear", id: "org.gnome.Settings", command: ["env", "XDG_CURRENT_DESKTOP=GNOME", "gnome-control-center"] },
    ]
    // The same app under two names.
    readonly property var twins: ({ "rustyard-rustyfiles": "com.rustyfiles.linux", "rustyard-rscode": "com.rokartur.rscode" })
    function same(id) { return twins[id] ?? id; }

    // ------------------------------------------------------------ the dock
    // The pinned apps, in your order. Kept on disk.
    property var pins: first.map(a => a.id)
    readonly property var pinned: pins.filter(id => entry(id))
    // The launcher of an app. After a boot the list of apps comes later than the dock, and byId alone does not tell
    // when it is there: reading the list here makes everything that asks look again.
    function entry(id) { return DesktopEntries.applications.values.length ? DesktopEntries.byId(id) : null; }
    // Open apps without a fixed place, so a minimized window can always come back.
    readonly property var others: [...new Set(Niri.windows.filter(w => w.app_id).map(w => owner(w.app_id)))].filter(id => !pins.includes(id)).sort()
    FileView { id: kept; path: Quickshell.statePath("dock.json"); printErrors: false; property bool seen: false
        onLoaded: { if (seen) return; seen = true; try { const l = JSON.parse(text()); if (Array.isArray(l)) root.pins = l; } catch (e) {} } }
    function setPins(list) { kept.seen = true; pins = list; kept.setText(JSON.stringify(list)); }
    function pin(id, at) { const l = pins.filter(p => p !== id); l.splice(at ?? l.length, 0, id); setPins(l); }
    function unpin(id) { setPins(pins.filter(p => p !== id)); }

    // Which app a window belongs to: its app id is not always the .desktop name.
    function owner(appId) {
        if (pins.includes(appId) || first.some(a => a.id === appId)) return appId;
        const low = appId.toLowerCase(), e = all.find(e => e.id === appId || e.startupClass?.toLowerCase() === low) ?? DesktopEntries.heuristicLookup(appId);
        return same(e?.id ?? appId);
    }
    function wins(id) { return Niri.windows.filter(w => w.app_id && owner(w.app_id) === id).sort((a, b) => a.id - b.id); }
    function info(id) {
        const own = first.find(a => a.id === id);
        const e = entry(id) ?? DesktopEntries.heuristicLookup(id);
        if (own) return Object.assign({ image: e?.icon ?? "" }, own);
        return { name: e ? label(e) : id, icon: glyphs[id] ?? "", image: e?.icon ?? "", id: id };
    }
    function shade(id) { const i = first.findIndex(a => a.id === id); return i >= 0 ? i : tones[id] ?? 1; }

    // The menu of one app: { id, x, y } on the screen, y being its lower edge. Null when closed.
    property var menu: null
    // An app being dragged out of the app menu: { id, x, y } on the screen. The dock makes room for it.
    property var carry: null
    property bool taken: false      // the dock would take it here
    signal carryDropped
    function close(id) { for (const w of wins(id)) Quickshell.execDetached(["niri", "msg", "action", "close-window", "--id", String(w.id)]); }
    function end(id) { Quickshell.execDetached([Quickshell.shellPath("end-task.sh"), ...wins(id).map(w => w.pid + ":" + w.id)]); }
    // Apps that run in the same program and would end with it, like Sheets and Writer.
    function together(id) {
        const mine = new Set(wins(id).map(w => w.pid));
        return [...new Set(Niri.windows.filter(w => w.app_id && mine.has(w.pid) && owner(w.app_id) !== id).map(w => info(owner(w.app_id)).name))];
    }

    readonly property var glyphs: {
        const g = { "rustyard-rustyfiles": "rustyfiles", "rustyard-rscode": "rscode", "rustyard-zed": "zed", "dev.zed.Zed": "zed", "com.anthropic.Claude": "claude", "zen": "zen", "zen-browser": "zen", "firefox": "firefox",
            "rustyard-gridcraft": "gridcraft", "rustyard-pdfcraft": "pdfcraft", "rustyard-photocraft": "photocraft", "org.gnome.Loupe": "pic",
            "org.gnome.Snapshot": "camera", "org.gnome.Showtime": "video", "rygel-preferences": "wifi",
            "org.gnome.Boxes": "boxes", "org.gnome.Calculator": "calc", "org.gnome.Characters": "letters", "org.gnome.clocks": "clock", "org.gnome.ColorProfileViewer": "palette",
            "org.gnome.Connections": "link", "org.gnome.Contacts": "contact", "org.gnome.baobab": "pie", "org.gnome.DiskUtility": "disk", "org.gnome.SimpleScan": "scan",
            "org.gnome.Papers": "book", "org.fedoraproject.MediaWriter": "usb", "org.gnome.font-viewer": "fonts",
            "org.gnome.Yelp": "help", "libreoffice-impress": "loImpress", "libreoffice-startcenter": "loStart", "org.libreoffice.LibreOffice": "loStart", "org.libreoffice.LibreOffice.calc": "loCalc", "org.libreoffice.LibreOffice.writer": "loWriter", "org.libreoffice.LibreOffice.impress": "loImpress", "org.gnome.Logs": "list", "org.gnome.Maps": "pin", "org.freedesktop.MalcontentControl": "shield",
            "org.gnome.Software": "bag", "org.gnome.SystemMonitor": "pulse", "org.gnome.Ptyxis": "term", "org.gnome.TextEditor": "pen", "org.gnome.Weather": "cloudSun", "slack": "slack", "com.slack.Slack": "slack", "com.rtosta.zapzap": "whatsapp", "com.discordapp.Discord": "discord", "discord": "discord" };
        for (const a of first) g[a.id] = a.icon;
        return g;
    }

    // Doubles and helpers that would only add noise to the all-apps screen.
    readonly property var hidden: ["footclient", "foot-server", "gnome-system-monitor-kde"]
    readonly property var names: ({ "foot": "Terminal", "rustyard-rustyfiles": "RustyFiles", "org.gnome.baobab": "Disk Usage", "org.fedoraproject.MediaWriter": "Media Writer", "org.gnome.ColorProfileViewer": "Color Profiles", "com.rtosta.zapzap": "WhatsApp" })

    function label(e) { return names[e.id] ?? e.name; }
    // Quickshell lists an app again each time programs are installed or removed: keep the newest copy.
    readonly property var all: [...new Map(DesktopEntries.applications.values.map(e => [e.id, e])).values()]
        .filter(e => !e.noDisplay && e.name && !hidden.includes(e.id)).sort((a, b) => label(a).localeCompare(label(b)))
    readonly property var tones: { const t = {}; all.forEach((e, i) => t[e.id] = (i + Math.floor(i / 6)) % 3); return t; }
    function tone(e) { return tones[e?.id] ?? 0; }

    readonly property var groups: ["All", "Work", "Media", "Internet", "Tools"]
    function groupOf(e) {
        const has = (...c) => c.some(x => e.categories.includes(x));
        return has("Network") ? 3 : has("Office", "Development") && !has("Emulator") ? 1 : has("AudioVideo", "Graphics") ? 2 : 4;
    }

    // How often each app was opened from here. Half of it is forgotten every 200 starts, so habits can change.
    property var uses: ({})
    readonly property var often: { const l = all.filter(e => uses[e.id] > 1).sort((a, b) => uses[b.id] - uses[a.id]).slice(0, 6); return l.length >= 4 ? l : []; }
    function count(id) {
        const u = Object.assign({}, uses); u[id] = (u[id] ?? 0) + 1;
        if (Object.values(u).reduce((a, b) => a + b, 0) > 200) for (const k in u) u[k] /= 2;
        uses = u; saved.setText(JSON.stringify(u));
    }
    FileView { id: saved; path: Quickshell.statePath("apps.json"); printErrors: false; property bool seen: false; onLoaded: { if (seen) return; seen = true; try { root.uses = JSON.parse(text()); } catch (e) {} } }
    property real fromX: 500        // the middle of the dock button, on the screen

    function start(id) {
        count(id);
        const own = first.find(a => a.id === id);
        if (own?.command) return Quickshell.execDetached(own.command);
        const entry = DesktopEntries.byId(id);
        if (!entry) return console.warn("no launcher named", id);
        if (entry.runInTerminal) Quickshell.execDetached(["foot", ...entry.command]);
        else entry.execute();
    }

    // Opens the app, or goes to its window, or to its next window when it is already in front.
    function activate(id) {
        const list = wins(id);
        if (!list.length) return start(id);
        const at = list.findIndex(w => w.is_focused);
        Niri.show(list[(at + 1) % list.length]);
    }

    // A click in the dock. Like activate, but an app that is already in front is minimized; with more windows open it goes to the next one.
    function press(id) {
        const open = wins(id).filter(w => w.workspace_id !== Niri.parkingId);
        if (open.length === 1 && open[0].is_focused) Niri.park(open[0]);
        else activate(id);
    }

    IpcHandler {
        target: "apps"
        function toggle(): void { root.open = !root.open; }
        function close(): void { root.open = false; }
        function press(id: string): void { root.press(id); }
        function pin(id: string): void { if (!root.pins.includes(id)) root.pin(id); }
        function search(text: string): void { root.query = text; }
    }
}
