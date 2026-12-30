pragma Singleton
// State and actions behind the user menu.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth

Singleton {
    id: root
    property string on: ""          // the screen that shows the menu, or empty
    property string section: ""     // "bluetooth": its list is open
    readonly property string login: Quickshell.env("USER")
    property string person: login
    property string picture: ""
    property bool canHibernate: false

    onOnChanged: if (on) { Panels.only(this); hibernate.running = true; light.reload(); } else section = "";

    // --------------------------------------------------------- Bluetooth
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool bluetoothOn: adapter?.enabled ?? false
    readonly property var gadgets: [...Bluetooth.devices.values].filter(d => d.paired || (d.deviceName && d.deviceName !== d.address))
        .sort((a, b) => b.connected - a.connected || b.paired - a.paired || a.name.localeCompare(b.name)).slice(0, 14)
    readonly property var gadget: gadgets.find(d => d.connected) ?? null
    function setBluetooth(yes) {
        Quickshell.execDetached(["sh", "-c", yes ? "rfkill unblock bluetooth; sleep 0.6; bluetoothctl power on" : "bluetoothctl power off"]);
    }
    function useGadget(d) {
        if (d.connected) d.disconnect();
        else if (d.paired) d.connect();
        else { d.trusted = true; d.pair(); }
    }
    Binding { when: root.bluetoothOn; target: root.adapter; property: "discovering"; value: root.section === "bluetooth" }

    // -------------------------------------------------------- brightness
    property real brightness: 1
    property real brightest: 0
    property string panel: ""
    function setBrightness(x) {
        brightness = Math.max(0.05, Math.min(1, x));
        if (!dim.running) dim.start();
    }
    function readBrightness() { light.reload(); }
    // At most one change every 40 ms while the slider is dragged.
    Timer { id: dim; interval: 40; onTriggered: Quickshell.execDetached(["brightnessctl", "-q", "-c", "backlight", "set", Math.round(root.brightness * root.brightest) + ""]) }
    FileView { id: light; path: root.panel ? root.panel + "/brightness" : ""; onLoaded: if (root.brightest) root.brightness = Number(text()) / root.brightest }

    // ------------------------------------------------------------- power
    function run(what) {
        on = "";
        Quickshell.execDetached({
            lock: ["sh", "-c", "exec ~/.local/lib/cu29/lock"],
            sleep: ["systemctl", "suspend"],
            hibernate: ["systemctl", "hibernate"],
            logout: ["niri", "msg", "action", "quit", "--skip-confirmation"],
            restart: ["systemctl", "reboot"],
            off: ["systemctl", "poweroff"]
        }[what]);
    }
    Process {
        id: hibernate
        command: ["busctl", "call", "org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager", "CanHibernate"]
        stdout: SplitParser { onRead: line => root.canHibernate = line.includes('"yes"') }
    }
    Process {
        running: true
        command: ["sh", "-c", 'getent passwd "$USER" | cut -d: -f5 | cut -d, -f1 | sed "s/^/name /"; for f in ~/.face "/var/lib/AccountsService/icons/$USER"; do [ -r "$f" ] && echo "face $f" && break; done; for b in /sys/class/backlight/*; do [ -e "$b" ] && echo "panel $(cat $b/max_brightness) $b" && break; done']
        stdout: SplitParser {
            onRead: line => {
                const kind = line.split(" ", 1)[0], rest = line.slice(kind.length + 1);
                if (kind === "name" && rest) root.person = rest;
                if (kind === "face") root.picture = "file://" + rest;
                if (kind === "panel") { root.brightest = Number(rest.split(" ")[0]); root.panel = rest.slice(rest.indexOf(" ") + 1); light.reload(); }
            }
        }
    }
    IpcHandler {
        target: "menu"
        function toggle(): void { root.on = root.on ? "" : (Niri.workspaces.find(w => w.is_focused)?.output ?? ""); }
        function open(section: string): void { root.section = section; root.on = Niri.workspaces.find(w => w.is_focused)?.output ?? ""; }
    }
}
