pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Your choices, from ~/.config/cu29/settings.json. A change counts at once. Everything here is off until you turn it on.
Singleton {
    id: root
    property var got: ({})
    readonly property bool prayers: got.prayers === true        // prayer times in the clock panel and the bar
    readonly property bool slack: got.slack === true            // active or away, from Slack's menu in the dock
    readonly property string icons: got.icons ?? "copper"       // app icons: "copper" (your own, in copper tones), "color" (as they are) or "lines" (drawn for cu29)
    readonly property string city: String(got.city ?? "")       // for the weather and prayers. Empty: the city of the time zone
    // The laptop's own devices, for the filters in sound/. Written by install.py --sound.
    readonly property string speakers: got.speakers ?? ""
    readonly property string headphones: got.headphones ?? ""

    FileView {
        path: Quickshell.env("HOME") + "/.config/cu29/settings.json"
        printErrors: false; watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.got = JSON.parse(text()) ?? {}; } catch (e) { console.warn("settings.json has a mistake:", e); } }
    }
}
