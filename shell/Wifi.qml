pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

// State and actions behind the Wi-Fi panel.
Singleton {
    id: root
    property string on: ""          // the screen that shows the panel, or empty
    readonly property var device: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property bool enabled: Networking.wifiEnabled
    readonly property bool blocked: !Networking.wifiHardwareEnabled     // the switch or key on the laptop
    readonly property bool online: Networking.devices.values.some(d => d.connected)
    function turn(yes) { Networking.wifiEnabled = yes; }

    readonly property var network: device?.networks.values.find(n => n.connected) ?? null
    // Strength counts in steps, so the list does not jump around.
    function bars(n) { return n.signalStrength > 0.6 ? 3 : n.signalStrength > 0.35 ? 2 : 1; }
    readonly property var networks: [...(device?.networks.values ?? [])].filter(n => n.name)
        .sort((a, b) => b.connected - a.connected || b.known - a.known || bars(b) - bars(a) || a.name.localeCompare(b.name)).slice(0, 40)
    Binding { when: root.device !== null; target: root.device; property: "scannerEnabled"; value: root.on !== "" && root.enabled }

    property string chosen: ""      // the network whose buttons are shown; "\n" is "another network"
    property string joining: ""     // being joined right now
    property string problem: ""
    property string facts: ""       // address, band and speed of the connection
    onOnChanged: { if (on) { Panels.only(this); more.running = true; } chosen = ""; problem = ""; }
    onNetworkChanged: { facts = ""; if (on) more.running = true; }
    onChosenChanged: problem = ""

    function open(n) { return n.security === WifiSecurityType.Open || n.security === WifiSecurityType.Owe; }
    // Company networks want a user name too; nmcli cannot ask for that here.
    function company(n) { return [WifiSecurityType.Wpa2Eap, WifiSecurityType.WpaEap, WifiSecurityType.Wpa3SuiteB192, WifiSecurityType.DynamicWep, WifiSecurityType.Leap].includes(n.security); }
    function forget(n) { chosen = ""; n.forget(); }
    function leave(n) { chosen = ""; n.disconnect(); }

    function join(name, password, hidden) {
        if (nmcli.running || !name) return;
        joining = name; problem = "";
        nmcli.secret = password;
        nmcli.command = ["nmcli", "--wait", "40", "--ask", "device", "wifi", "connect", name].concat(hidden ? ["hidden", "yes"] : []);
        nmcli.running = true;
    }
    // The password goes in through standard input, so it never shows in the list of programs.
    Process {
        id: nmcli
        property string secret
        stdinEnabled: true
        onStarted: { write(secret + "\n"); secret = ""; }
        onExited: code => {
            root.joining = "";
            if (code === 0) root.chosen = "";
            else root.problem = code === 10 ? "Not found. Check the name." : "Could not join. Check the password.";
        }
    }

    property bool looking: false
    function refresh() { looking = true; scan.running = true; done.restart(); }
    Process { id: scan; command: ["nmcli", "device", "wifi", "rescan"] }
    Timer { id: done; interval: 3500; onTriggered: root.looking = false }

    Process {
        id: more
        command: ["sh", "-c", 'd=$1; nmcli -g IP4.ADDRESS device show "$d" | cut -d/ -f1 | head -1; nmcli -t -f ACTIVE,FREQ,RATE device wifi list ifname "$d" --rescan no | grep ^yes | head -1', "sh", root.device?.name ?? ""]
        stdout: StdioCollector {
            onStreamFinished: {
                const [address, line] = text.split("\n"), [, freq, rate] = (line ?? "").split(":");
                root.facts = [parseInt(freq) > 5900 ? "6 GHz" : parseInt(freq) > 4000 ? "5 GHz" : freq ? "2.4 GHz" : "", rate ?? "", address].filter(x => x).join(", ");
            }
        }
    }
    IpcHandler { target: "wifi"; function toggle(): void { root.on = root.on ? "" : Panels.here(); } }
}
