pragma Singleton
import QtQuick
import Quickshell

// Only one panel under the bar at a time.
Singleton {
    function only(one) { for (const p of [Menu, Day, Wifi, Sound, Tabs, Setups, Screens, Media]) if (p !== one) p.on = ""; if (one) Apps.open = false; }
    function here() { return Niri.workspaces.find(w => w.is_focused)?.output ?? Quickshell.screens[0]?.name ?? ""; }
}
