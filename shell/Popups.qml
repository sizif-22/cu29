import QtQuick
import Quickshell
import Quickshell.Io

// Zen's popups (a Google sign-in, for example) open floating, at the size they ask for.
// Zen gives popups and normal windows the same name. So while a Zen window is open, every further one opens floating,
// and one that turns out to be as large as the others goes to its normal place.
Scope {
    id: root
    readonly property string app: "app.zen_browser.zen"
    readonly property bool more: Niri.windows.some(w => w.app_id === app)
    property var seen: null         // ids of Zen's windows
    onMoreChanged: write()
    Component.onCompleted: write()
    function write() {
        rule.setText("// Written by shell/Popups.qml while the browser is open.\n" + (more
            ? 'window-rule {\n    match app-id="^' + app.replace(/\./g, "\\\\.") + '$"\n    open-floating true\n}\n' : ""));
    }
    Connections {
        target: Niri
        function onWindowsChanged() {
            const now = Niri.windows.filter(w => w.app_id === root.app);
            for (const w of now) {
                if (!root.seen || root.seen.includes(w.id) || !w.is_floating || w.title === "Picture-in-Picture") continue;
                const [wide, high] = w.layout?.window_size ?? [0, 0];
                const like = now.some(o => o.id !== w.id && !o.is_floating && wide >= 0.9 * o.layout.window_size[0] && high >= 0.85 * o.layout.window_size[1]);
                if (like || wide > 1400) Quickshell.execDetached(["niri", "msg", "action", "move-window-to-tiling", "--id", String(w.id)]);
            }
            root.seen = now.map(w => w.id);
        }
    }
    FileView { id: rule; path: Quickshell.env("HOME") + "/.config/niri/popups.kdl"; printErrors: false }
}
