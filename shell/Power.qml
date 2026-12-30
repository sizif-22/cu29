pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower

// The battery, and the moments that matter: charger in, charger out, nearly empty.
Singleton {
    id: root
    readonly property var battery: UPower.displayDevice
    readonly property bool present: battery?.isLaptopBattery ?? false
    readonly property bool plugged: !UPower.onBattery
    readonly property int percent: Math.round((battery?.percentage ?? 0) * 100)
    readonly property bool low: present && !plugged && percent <= 15
    readonly property bool empty: present && !plugged && percent <= 5
    signal pluggedIn
    signal pluggedOut
    signal gettingLow
    signal nearlyEmpty

    // The first answers after a start are not news.
    property bool ready: false
    property bool was: plugged
    Timer { interval: 6000; running: true; onTriggered: { root.was = root.plugged; root.ready = true; if (root.empty) root.nearlyEmpty(); else if (root.low) root.gettingLow(); } }
    // A loose plug goes on and off: wait until it holds.
    Timer { id: hold; interval: 350; onTriggered: { if (root.was === root.plugged) return; root.was = root.plugged; if (root.plugged) root.pluggedIn(); else root.pluggedOut(); } }
    onPluggedChanged: if (ready && present) hold.restart()
    onLowChanged: if (ready && low && !empty && percent > 0) gettingLow()
    onEmptyChanged: if (ready && empty && percent > 0) nearlyEmpty()

    // "full in 27 min", when it is known.
    function until() {
        const s = battery?.timeToFull ?? 0, m = Math.round(s / 60);
        return plugged && m > 0 && m < 1440 ? "Full in " + Day.span(m) : percent >= 99 ? "Full" : "";
    }
}
