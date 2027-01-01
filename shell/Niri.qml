pragma Singleton
// Workspaces and windows, kept current by niri's event stream.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var workspaces: []
    property var windows: []
    signal screenshot(string path)
    property var languages: []      // keyboard layouts
    property int language: 0
    readonly property bool arabic: (languages[language] ?? "").startsWith("Arabic")

    // The workspace that holds minimized windows. See niri/patch.
    readonly property string parking: "minimized"
    readonly property var parkingId: workspaces.find(w => w.name === parking)?.id ?? -1

    // True while the window in front fills the whole screen on this output.
    function filled(screen) {
        const ws = workspaces.find(w => w.is_active && w.output === screen?.name);
        const win = windows.find(w => w.id === ws?.active_window_id);
        return (win?.layout?.window_size?.[0] ?? 0) >= (screen?.width ?? Infinity);
    }

    // Go to a window. A minimized one comes back to the workspace in use.
    function show(win) {
        const act = (...a) => ["niri", "msg", "action", ...a];
        const ws = workspaces.find(w => w.is_focused);
        if (win.workspace_id === parkingId && ws && ws.id !== parkingId)
            Quickshell.execDetached(["sh", "-c", 'niri msg action move-window-to-workspace --window-id "$1" --focus true "$2"; niri msg action focus-window --id "$1"', "sh", String(win.id), ws.name ?? String(ws.idx)]);
        else
            Quickshell.execDetached(act("focus-window", "--id", String(win.id)));
    }

    function park(win) { Quickshell.execDetached(["niri", "msg", "action", "move-window-to-workspace", "--window-id", String(win.id), "--focus", "false", parking]); }

    // The video that the browser pops out comes along to the tab in use, on its own screen. Minimized, it stays away.
    function follow() {
        for (const win of windows) {
            if (!win.is_floating || win.title !== "Picture-in-Picture" || !/zen|firefox/i.test(win.app_id ?? "")) continue;
            const from = workspaces.find(w => w.id === win.workspace_id), to = workspaces.find(w => w.is_active && w.output === from?.output);
            if (!to || to.id === from.id || from.id === parkingId || to.id === parkingId) continue;
            Quickshell.execDetached(["niri", "msg", "action", "move-window-to-workspace", "--window-id", String(win.id), "--focus", "false", to.name ?? String(to.idx)]);
        }
    }
    Timer { id: settle; interval: 250; onTriggered: root.follow() }      // once more, after fast switching

    function focus(ws) {
        Quickshell.execDetached(["niri", "msg", "action", "focus-workspace", ws.name ?? String(ws.idx)]);
    }

    function handle(line) {
        let e;
        try { e = JSON.parse(line); } catch (err) { return; }
        if (e.WorkspacesChanged) {
            workspaces = e.WorkspacesChanged.workspaces.sort((a, b) => a.idx - b.idx);
        } else if (e.WorkspaceActivated) {
            const output = workspaces.find(w => w.id === e.WorkspaceActivated.id)?.output;
            // Minimized windows are out of sight: scrolling down to them goes back.
            if (e.WorkspaceActivated.id === parkingId && e.WorkspaceActivated.focused) Quickshell.execDetached(["niri", "msg", "action", "focus-workspace-previous"]);
            workspaces = workspaces.map(w => Object.assign({}, w, {
                is_active: w.output === output ? w.id === e.WorkspaceActivated.id : w.is_active,
                is_focused: e.WorkspaceActivated.focused ? w.id === e.WorkspaceActivated.id : w.is_focused
            }));
            follow(); settle.restart();
        } else if (e.WorkspaceActiveWindowChanged) {
            const c = e.WorkspaceActiveWindowChanged;
            workspaces = workspaces.map(w => w.id === c.workspace_id ? Object.assign({}, w, { active_window_id: c.active_window_id }) : w);
        } else if (e.WorkspaceUrgencyChanged) {
            const c = e.WorkspaceUrgencyChanged;
            workspaces = workspaces.map(w => w.id === c.id ? Object.assign({}, w, { is_urgent: c.urgent }) : w);
        } else if (e.WindowsChanged) {
            windows = e.WindowsChanged.windows;
        } else if (e.WindowOpenedOrChanged) {
            const w = e.WindowOpenedOrChanged.window;
            windows = [...windows.filter(x => x.id !== w.id).map(x => w.is_focused ? Object.assign({}, x, { is_focused: false }) : x), w];
            settle.restart();
        } else if (e.WindowUrgencyChanged) {
            const c = e.WindowUrgencyChanged;
            windows = windows.map(w => w.id === c.id ? Object.assign({}, w, { is_urgent: c.urgent }) : w);
        } else if (e.WindowClosed) {
            windows = windows.filter(w => w.id !== e.WindowClosed.id);
        } else if (e.WindowLayoutsChanged) {
            const sizes = new Map(e.WindowLayoutsChanged.changes);
            windows = windows.map(w => sizes.has(w.id) ? Object.assign({}, w, { layout: sizes.get(w.id) }) : w);
        } else if (e.KeyboardLayoutsChanged) {
            languages = e.KeyboardLayoutsChanged.keyboard_layouts.names;
            language = e.KeyboardLayoutsChanged.keyboard_layouts.current_idx;
        } else if (e.KeyboardLayoutSwitched) {
            const other = language !== e.KeyboardLayoutSwitched.idx;
            language = e.KeyboardLayoutSwitched.idx;
            if (other) Level.show("keys");
        } else if (e.ScreenshotCaptured) {
            screenshot(e.ScreenshotCaptured.path ?? "");
        } else if (e.WindowFocusTimestampChanged) {
            const t = e.WindowFocusTimestampChanged;
            windows = windows.map(w => w.id === t.id ? Object.assign({}, w, { focus_timestamp: t.focus_timestamp }) : w);
        } else if (e.WindowFocusChanged) {
            windows = windows.map(w => Object.assign({}, w, { is_focused: w.id === e.WindowFocusChanged.id }));
        }
    }

    Process {
        id: stream
        running: true
        command: ["niri", "msg", "-j", "event-stream"]
        stdout: SplitParser { onRead: line => root.handle(line) }
        onExited: retry.start()
    }
    Timer { id: retry; interval: 2000; onTriggered: stream.running = true }
}
