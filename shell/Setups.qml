pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Setups: one name opens a whole way of working. Super + S shows them, SetupsPanel.qml draws them.
// They live in ~/.config/cu29/setups.json: [{ id, name, icon, steps: [{ kind, tab, ... }] }]
//   zen: space, links   meeting: words, when ("now" | "before")   rscode, files: folder   slack: active
//   app: app            terminal: folder, command                 tab: the top bar's tab its window goes to
Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")
    // each: every app in its own tab. made: the tabs that made. was: the tab a step had before.
    readonly property string browser: "app.zen_browser.zen"
    property string on: ""              // the screen that shows the panel, or empty
    property var list: []
    property bool broken: false         // the file has a mistake: it is left alone
    onOnChanged: if (on) { Panels.only(this); look(); }

    readonly property var every: [
        { kind: "zen", icon: "globe", name: "Zen" }, { kind: "meeting", icon: "video", name: "Meeting" }, { kind: "rscode", icon: "code", name: "RSCode" },
        { kind: "slack", icon: "slack", name: "Slack" }, { kind: "app", icon: "grid", name: "App" }, { kind: "files", icon: "files", name: "Folder" }, { kind: "terminal", icon: "term", name: "Terminal" }]
    readonly property var kinds: every.filter(k => k.kind !== "slack" || Prefs.slack)      // what can be added
    readonly property var icons: ["bolt", "bag", "code", "globe", "desk", "chat", "book", "pen", "star", "music", "cup", "leaf", "moon", "sun", "heart", "ball"]
    function kindOf(step) { return every.find(k => k.kind === step.kind) ?? every[4]; }
    function base(path) { return (path ?? "").replace(/\/+$/, "").split("/").pop(); }
    function appName(id) { const e = Apps.all.find(e => e.id === id); return e ? Apps.label(e) : Apps.info(id).name; }
    function glyph(step) { return step.kind === "app" ? Apps.glyphs[step.app] ?? "grid" : kindOf(step).icon; }
    function say(step) {
        const n = links(step.links).length;
        const what = { zen: () => (step.space ? step.space + " space" : "the space you used last") + (n ? ", " + n + (n === 1 ? " link" : " links") : ""),
            meeting: () => step.words ? "“" + step.words + "” from your calendar" : "Choose the words in its title", rscode: () => base(step.folder) || "Choose a folder", files: () => base(step.folder) || "Choose a folder",
            slack: () => step.active === false ? "Open it" : "Open it and set you active", app: () => step.app ? appName(step.app) : "Choose an app", terminal: () => step.command || base(step.folder) || "Home" }[step.kind];
        return what ? what() : "";
    }

    // --------------------------------------------------------- your setups
    function save(l) { if (broken) return; list = l; file.setText(JSON.stringify(l, null, 2) + "\n"); }
    function change(id, parts) { save(list.map(s => s.id === id ? Object.assign({}, s, parts) : s)); }
    function changeStep(id, at, parts) { change(id, { steps: find(id).steps.map((s, i) => i === at ? Object.assign({}, s, parts) : s) }); if (parts.app && find(id).each) each(id, true); }
    function find(id) { return list.find(s => s.id === id) ?? null; }
    function key() { let n = 1; while (list.some(s => s.id === "s" + n)) n++; return "s" + n; }
    function add() { const id = key(); save([...list, { id: id, name: "New setup", icon: "bolt", steps: [] }]); return id; }
    function copy(id) { const s = find(id), to = key(); save([...list, Object.assign(JSON.parse(JSON.stringify(s)), { id: to, name: s.name + " 2", made: [], star: undefined })]); return to; }
    function remove(id) { save(list.filter(s => s.id !== id)); }
    // The one Super + Insert opens: the marked one, or the only one.
    readonly property var star: list.find(s => s.star) ?? (list.length === 1 && list[0].star !== false ? list[0] : null)
    function setStar(id, yes) { save(list.map(s => { const o = Object.assign({}, s); delete o.star; if (s.id === id) o.star = yes; return o; })); }
    function shift(l, at, by) { const out = [...l], to = at + by; if (to < 0 || to >= out.length) return l; out.splice(to, 0, out.splice(at, 1)[0]); return out; }
    function move(id, by) { save(shift(list, list.findIndex(s => s.id === id), by)); }
    function addStep(id, kind) {
        const fresh = { zen: { space: "", links: "" }, meeting: { words: "", when: "now" }, rscode: { folder: folders[0] ?? "" }, files: { folder: "" }, slack: { active: true }, app: { app: "" }, terminal: { folder: "", command: "" } }[kind];
        change(id, { steps: [...find(id).steps, Object.assign({ kind: kind, tab: "" }, fresh)] });
        // An app step gets its tab once its app is chosen.
        if (find(id).each) each(id, true);
    }
    // Every app in a tab of its own: the one it has, the one made for it, or a new one with its name. When the bar is full,
    // any that is left. Off gives the steps their old tabs back, and takes away the tabs it made if nothing is in them.
    function each(id, on) {
        const s = find(id);
        if (!s || broken) return;
        if (on) { change(id, spread(s, s.each !== true)); return; }
        change(id, { each: false, made: [], steps: s.steps.map(x => { const o = Object.assign({}, x, { tab: x.was ?? "" }); delete o.was; return o; }) });
        for (const t of s.made ?? []) if (Tabs.list.some(x => x.id === t) && !Tabs.windows(t).length && !list.some(o => o.steps.some(x => x.tab === t))) Tabs.remove(t);
    }
    function spread(s, fresh) {
        const taken = [], made = [...(s.made ?? [])], name = x => x.kind === "app" ? appName(x.app) : kindOf(x).name, free = t => t && !taken.includes(t.id);
        const out = s.steps.map(x => Object.assign({}, x, { was: fresh ? x.tab ?? "" : x.was ?? "" })), first = out.find(x => x.kind === "zen");
        const wants = out.filter(x => x.kind !== "meeting" && (x.kind !== "zen" || x === first) && (x.kind !== "app" || x.app));
        const give = (x, t) => { if (t) { x.tab = t; taken.push(t); return true; } return false; };
        const has = x => Tabs.list.find(t => free(t) && t.id === x.tab);
        const own = x => Tabs.list.find(t => free(t) && t.label.toLowerCase() === name(x).toLowerCase()) ?? Tabs.list.find(t => free(t) && t.id === { zen: "main", rscode: "code", files: "files" }[x.kind]);
        let rest = wants.filter(x => !give(x, has(x)?.id));
        rest = rest.filter(x => !give(x, own(x)?.id));
        for (const x of rest) { const t = Tabs.named(name(x)); if (t) made.push(t); if (!give(x, t) && !give(x, Tabs.list.find(free)?.id)) x.tab = ""; }
        // Zen is one window, however many steps it has.
        for (const x of out) if (x.kind === "zen") x.tab = first.tab;
        return { each: true, made: made, steps: out };
    }
    function match(text) {
        const q = text.trim().toLowerCase();
        const rank = s => { const n = s.name.toLowerCase(); return !q ? 1 : n.startsWith(q) ? 3 : n.split(/\s+/).some(w => w.startsWith(q)) ? 2 : n.includes(q) ? 1 : 0; };
        return list.map(s => ({ s: s, r: rank(s) })).filter(x => x.r).sort((a, b) => b.r - a.r).map(x => x.s);
    }
    FileView {
        id: file
        path: root.home + "/.config/cu29/setups.json"
        printErrors: false; watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            let l; try { l = JSON.parse(text()); } catch (e) { root.broken = true; return; }
            root.broken = !Array.isArray(l) || !l.every(s => s && s.id && typeof s.name === "string" && Array.isArray(s.steps));
            if (!root.broken) root.list = l;
        }
    }

    // ---------------------------------------------- what can be chosen
    property var spaces: []             // Zen's: { id, name, links }
    property var folders: []            // opened in RSCode, newest first
    property var meetings: []           // this month's events
    property bool known: false          // both answers are here
    property real looked: 0
    function look() { known = false; looked = Date.now(); info.running = true; days.command = [Day.helper, "events", Qt.formatDate(new Date(), "yyyy-MM")]; days.running = true; Slack.look(); }
    Process { id: info; command: [root.home + "/.local/share/cu29/setups/info.py"]; stdout: StdioCollector { onStreamFinished: { try { const d = JSON.parse(text); root.spaces = d.spaces; root.folders = d.folders; } catch (e) {} } } onExited: root.heard() }
    Process { id: days; stdout: SplitParser { onRead: line => { try { const d = JSON.parse(line); if (d.kind === "events") root.meetings = d.events; } catch (e) {} } } onExited: root.heard() }
    // The calendar is slower: only a setup with a meeting waits for it.
    function heard() { if (!info.running && (!days.running || (job && !job.setup.steps.some(x => x.kind === "meeting")))) { known = true; if (job) go(); } }

    function links(text) { return (text ?? "").split(/[\s,]+/).filter(l => l).map(l => /^https?:\/\//i.test(l) ? l : /^[a-z][a-z0-9+.-]*:/i.test(l) && !/^[^:]+:\d+(\/|$)/.test(l) ? "" : (/^(localhost|127\.)/.test(l) ? "http://" : "https://") + l).filter(l => l); }
    // Is it open in that space already? A plain site counts as open with any page of it.
    function there(link, space) {
        const plain = u => u.replace(/#.*$/, "").replace(/\/(?=\?|$)/, "").toLowerCase(), site = /^https?:\/\/[^\/?#]+\/?$/i.test(link), want = plain(link);
        return (spaces.find(s => s.name === space || s.id === space)?.links ?? []).some(u => { const has = plain(u); return has === want || (site && has.startsWith(want + "/")) || (site && has.startsWith(want + "?")); });
    }
    // Today's meeting with those words that is not over: the running or the next one.
    function meeting(words) {
        const q = (words ?? "").trim().toLowerCase(), now = Date.now(), end = new Date(new Date().setHours(24, 0, 0, 0)).getTime();
        return q ? meetings.filter(e => !e.allDay && e.end > now && e.start < end && e.title.toLowerCase().includes(q)).sort((a, b) => a.start - b.start)[0] ?? null : null;
    }

    // ------------------------------------------------------------- going
    property var job: null              // { setup, wrong: [], wait: [{ app, step, before, since }], front }
    function run(id) {
        const s = find(id);
        on = "";
        if (!s || job) return;
        if (!s.steps.length) { Island.push({ title: s.name, body: "It has no steps yet. Super + S, then the pen", glyph: s.icon, seconds: 5 }); return; }
        job = { setup: s, wrong: [], wait: [], front: "", started: false };
        const paths = s.steps.filter(x => x.folder && x.kind !== "zen").map(x => full(x.folder));
        check.command = ["sh", "-c", 'for p; do [ -d "$p" ] || echo "$p"; done', "sh", ...paths];
        check.running = true;
        if (!known || Date.now() - looked > 60000) look();
    }
    function full(path) { return path.replace(/^~(?=\/|$)/, home); }
    property var missing: []
    Process { id: check; stdout: StdioCollector { onStreamFinished: root.missing = text.split("\n").filter(l => l) } onExited: if (root.known && root.job) root.go() }
    function zen(args) { Quickshell.execDetached(["flatpak", "run", "--branch=stable", "--command=launch-script.sh", browser, ...args]); }

    function go() {
        if (!job || job.started || check.running) return;
        job.started = true;
        const s = job.setup, taken = new Set();
        const expect = (app, step, hint) => job.wait.push({ app: app, step: step, hint: hint ?? "", before: Niri.windows.map(w => w.id), since: Date.now() });
        for (const step of s.steps) {
            if (step.folder && missing.includes(full(step.folder))) { job.wrong.push("No folder " + base(step.folder)); continue; }
            if (step.kind === "zen") {
                const space = step.space ?? "", open = links(step.links).filter(l => !there(l, space)), args = space ? ["--space", space] : [];
                if (space && spaces.length && !spaces.some(x => x.name === space)) { job.wrong.push("Zen has no space “" + space + "”"); args.length = 0; }
                // Meetings go into the first browser step, so Zen starts once.
                for (const m of taken.size ? [] : s.steps.filter(x => x.kind === "meeting")) { taken.add(m); const link = join(m, space); if (link) open.push(link); }
                expect(browser, step);
                zen([...args, ...open]);
            } else if (step.kind === "meeting") {
                if (taken.has(step)) continue;
                const link = join(step, "");
                if (link) { expect(browser, step); zen([link]); }
            } else if (step.kind === "rscode") {
                if (!step.folder) { job.wrong.push("RSCode has no folder yet"); continue; }
                expect("com.rokartur.rscode", step, base(step.folder));
                Quickshell.execDetached([home + "/.local/lib/cu29/rscode", full(step.folder)]);
            } else if (step.kind === "files") {
                expect("com.rustyfiles.linux", step);
                Quickshell.execDetached([home + "/.local/lib/cu29/rustyfiles", full(step.folder || "~")]);
            } else if (step.kind === "terminal") {
                const shell = Quickshell.env("SHELL") || "bash";
                expect("foot", step, "\u0000");
                Quickshell.execDetached(["foot", "-D", full(step.folder || "~"), ...(step.command ? [shell, "-ic", step.command + "\nexec " + shell] : [])]);
            } else {
                const app = step.kind === "slack" ? "slack" : step.app;
                if (!app || !Apps.entry(app)) { job.wrong.push(app ? app + " is not installed" : "An app step is still empty"); continue; }
                expect(app, step);
                if (!Apps.wins(app).length) Apps.start(app);
                if (step.kind === "slack" && Prefs.slack && step.active !== false) { if (Slack.linked) Slack.set("active"); else { job.wrong.push("Slack opens, but is not connected to set you active"); job.connect = true; } }
            }
        }
        watch.restart();
    }
    // The link to open now, or nothing: it waits for its time, or there is no such meeting left.
    function join(step, space) {
        const m = meeting(step.words);
        if (!m) { job.note = step.words ? "No “" + step.words + "” left today" : "A meeting step is still empty"; return ""; }
        if (!m.link) { job.wrong.push(m.title + " has no link"); return ""; }
        if (step.when !== "before" || m.start - Date.now() < 300000) return m.link;
        later.list = JSON.stringify([...JSON.parse(later.list).filter(x => x.link !== m.link || x.start !== m.start), { link: m.link, title: m.title, start: m.start, end: m.end, space: space }]);
        job.note = m.title + " opens at " + Qt.formatTime(new Date(m.start - 300000), "HH:mm");
        return "";
    }
    // Meetings that open by themselves, 5 minutes before.
    PersistentProperties { id: later; reloadableId: "setups-later"; property string list: "[]" }
    SystemClock { id: clock; precision: SystemClock.Minutes; onDateChanged: root.due() }
    function due() {
        const all = JSON.parse(later.list), now = Date.now(), ready = all.filter(m => m.start - now <= 300000);
        if (!ready.length) return;
        later.list = JSON.stringify(all.filter(m => !ready.includes(m)));
        for (const m of ready.filter(m => m.end > now)) { zen([...(m.space ? ["--space", m.space] : []), m.link]); Island.push({ title: m.title, body: "Opened in Zen", glyph: "video", seconds: 6 }); }
    }

    // Each step's window: the new one, or the one that was there. It goes to its tab.
    Timer {
        id: watch
        interval: 400; repeat: true
        onTriggered: {
            const job = root.job; if (!job) return stop();
            const at = w => w.focus_timestamp ? w.focus_timestamp.secs : 0;
            job.wait = job.wait.filter(e => {
                const mine = Apps.wins(e.app).sort((a, b) => at(b) - at(a)), age = Date.now() - e.since, fresh = mine.find(w => !e.before.includes(w.id));
                const win = fresh ?? (e.hint ? mine.find(w => w.title.includes(e.hint)) ?? (age > 8000 && e.hint !== "\u0000" ? mine[0] : null) : mine[0]);
                if (!win) { if (age > 45000) { job.wrong.push(root.kindOf(e.step).name + " did not open"); return false; } return true; }
                if (fresh) for (const o of job.wait) o.before = [...o.before, win.id];
                if (!job.front || e.step === job.setup.steps[0]) job.front = String(win.id);
                const tab = Niri.workspaces.find(w => w.name === e.step.tab), here = Niri.workspaces.find(w => w.is_focused);
                const to = tab ?? (win.workspace_id === Niri.parkingId ? here : null);
                if (to && to.id !== win.workspace_id) Quickshell.execDetached(["niri", "msg", "action", "move-window-to-workspace", "--window-id", String(win.id), "--focus", "false", to.name ?? String(to.idx)]);
                return false;
            });
            if (job.wait.length) return;
            stop();
            const s = job.setup;
            // The first step ends up in front.
            if (job.front) front.restart();
            front.win = job.front;
            const text = [...job.wrong, ...(job.note ? [job.note] : [])].join(". ");
            Island.push({ title: s.name + (job.wrong.length ? "" : " is ready"), body: text || [...new Set(s.steps.map(x => x.kind === "app" ? root.appName(x.app) : root.kindOf(x).name))].join(", "), glyph: s.icon, seconds: text ? 9 : 4,
                buttons: job.connect ? [{ text: "Connect Slack", run: () => Slack.connectIt() }] : undefined });
            root.job = null;
        }
    }
    Timer { id: front; property string win: ""; interval: 300; onTriggered: Quickshell.execDetached(["niri", "msg", "action", "focus-window", "--id", win]) }

    IpcHandler {
        target: "setups"
        function toggle(): void { root.on = root.on ? "" : Panels.here(); }
        function star(): void { if (root.star) root.run(root.star.id); else { root.on = Panels.here(); Island.push({ title: "No default setup yet", body: "Open one with the pen and turn on “Default setup”", glyph: "fav", seconds: 5 }); } }
        function each(name: string, on: bool): void { const s = root.match(name)[0]; if (s) root.each(s.id, on); }
        function run(name: string): void { const s = root.match(name)[0]; if (s) root.run(s.id); }
    }
}
