import QtQuick
import Quickshell

// Networks in reach. A click on one shows what can be done with it.
Sheet {
    id: root
    open: Wifi.on !== "" && Wifi.on === screen?.name
    panelWidth: 372
    panelHeight: all.implicitHeight + 34
    fromX: centerX
    onDismissed: Wifi.on = ""
    onOpenChanged: if (open) { all.forceActiveFocus(); list.contentY = 0; }

    Column {
        id: all
        x: 18; y: 18
        width: parent.width - 36
        spacing: 12
        focus: true
        Keys.onEscapePressed: Wifi.on = ""

        Item {
            width: parent.width; height: 34
            Text { anchors.verticalCenter: parent.verticalCenter; text: "Wi-Fi"; color: Theme.cream; font { family: Theme.font; pixelSize: 19; weight: Font.DemiBold } }
            Rectangle {
                anchors { right: power.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                visible: Wifi.enabled
                width: 34; height: 34; radius: 11
                color: again.containsMouse ? Theme.active : "transparent"
                Accessible.role: Accessible.Button
                Accessible.name: "Look for networks again"
                Icon {
                    id: arrow
                    anchors.centerIn: parent; name: "restart"; size: 18
                    RotationAnimation on rotation { running: Wifi.looking && root.open; from: 0; to: 360; duration: 900; loops: Animation.Infinite; onRunningChanged: if (!running) arrow.rotation = 0 }
                }
                MouseArea { id: again; anchors.fill: parent; hoverEnabled: true; enabled: !Wifi.looking; onClicked: Wifi.refresh() }
            }
            Toggle { id: power; anchors { right: parent.right; verticalCenter: parent.verticalCenter } on: Wifi.enabled; enabled: !Wifi.blocked; Accessible.name: "Wi-Fi"; onToggled: Wifi.turn(!Wifi.enabled) }
        }

        Text {
            visible: !Wifi.enabled || !Wifi.networks.length
            width: parent.width; height: 44
            verticalAlignment: Text.AlignVCenter
            text: Wifi.blocked ? "Turned off by a key or switch on the laptop" : Wifi.enabled ? "Looking for networks" : "Wi-Fi is off"
            color: Theme.dim
            font { family: Theme.font; pixelSize: 15 }
        }

        Flickable {
            id: list
            SmoothWheel { list: list; step: 90 }
            visible: Wifi.enabled && Wifi.networks.length > 0
            x: -6
            width: parent.width + 12; height: Math.min(500, rows.implicitHeight)
            contentHeight: rows.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: rows
                width: list.width
                Repeater {
                    // Keeps the rows alive while strengths change, so typing is not interrupted.
                    model: ScriptModel { values: Wifi.networks }
                    Entry { required property var modelData; net: modelData }
                }
                Entry { net: null }
            }
        }
    }

    // One network, or with net null: one that does not show its name.
    component Entry: Rectangle {
        id: entry
        property var net
        readonly property string key: net?.name ?? "\n"
        readonly property bool chosen: Wifi.chosen === key
        readonly property bool here: net?.connected ?? false
        readonly property bool busy: (net?.stateChanging ?? false) || (net !== null && Wifi.joining === net.name)
        readonly property bool company: net !== null && !net.known && Wifi.company(net)
        // A saved network asks again after its password was refused.
        readonly property bool asks: net === null || (!here && !company && !Wifi.open(net) && (!net.known || (chosen && Wifi.problem !== "")))
        function go() {
            if (net === null) Wifi.join(name.text, secret.text, true);
            else if (asks) Wifi.join(net.name, secret.text, false);
            else if (net.known) { net.connect(); Wifi.chosen = ""; }
            else Wifi.join(net.name, "", false);
            secret.text = "";
        }
        // Brings the opened row into view.
        function show() { if (chosen) list.contentY = Math.max(0, Math.min(y, Math.max(list.contentY, y + height - Math.min(500, rows.implicitHeight)))); }
        onHeightChanged: show()
        width: rows.width
        height: body.height
        radius: 14
        color: chosen || here ? "#14f7dcc0" : pick.containsMouse ? "#0df7dcc0" : "transparent"
        onChosenChanged: { secret.text = ""; if (!chosen) { if (!Wifi.chosen) all.forceActiveFocus(); return; } Qt.callLater(show); if (net === null) name.input.forceActiveFocus(); else if (asks) secret.input.forceActiveFocus(); }

        Column {
            id: body
            width: parent.width
            Item {
                width: parent.width; height: entry.here ? 56 : 42
                Icon {
                    id: mark
                    x: 12; anchors.verticalCenter: parent.verticalCenter; size: 19
                    name: entry.net === null ? "search" : ["wifi1", "wifi2", "wifi"][Wifi.bars(entry.net) - 1]
                    color: entry.here ? Theme.copper : Theme.ink
                }
                Icon { visible: entry.net !== null; anchors.fill: mark; name: "wifi"; size: 19; color: mark.color; opacity: 0.28 }
                Column {
                    anchors { left: mark.right; leftMargin: 12; right: note.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: entry.net?.name ?? "Another network"; color: Theme.ink; font { family: Theme.font; pixelSize: 15; weight: entry.here ? Font.DemiBold : Font.Normal } }
                    Text { visible: entry.here && Wifi.facts !== ""; width: parent.width; elide: Text.ElideRight; text: Wifi.facts; color: Theme.dim; font { family: Theme.font; pixelSize: 13; features: ({ "tnum": 1 }) } }
                }
                Text {
                    id: note
                    anchors { right: shut.left; rightMargin: shut.visible ? 8 : 0; verticalCenter: parent.verticalCenter }
                    text: entry.busy ? (entry.here ? "Leaving" : "Connecting") : entry.here ? "Connected" : entry.net?.known ? "Saved" : ""
                    color: entry.here || entry.busy ? Theme.copper : Theme.dim
                    font { family: Theme.font; pixelSize: 13 }
                }
                Icon { id: shut; visible: entry.net !== null && !entry.net.known && !Wifi.open(entry.net); width: visible ? 14 : 0; anchors { right: parent.right; rightMargin: 13; verticalCenter: parent.verticalCenter } name: "lock"; size: 14; color: Theme.dim }
                MouseArea { id: pick; anchors.fill: parent; hoverEnabled: true; onClicked: { Wifi.chosen = entry.chosen ? "" : entry.key; if (!Wifi.chosen) all.forceActiveFocus(); } }
            }
            Column {
                visible: entry.chosen
                x: 12; width: parent.width - 24
                spacing: 10
                topPadding: 2; bottomPadding: 12
                Text { visible: entry.company; width: parent.width; wrapMode: Text.Wrap; text: "This one wants a user name and a password. That is not possible from here."; color: Theme.dim; font { family: Theme.font; pixelSize: 14 } }
                Field { id: name; visible: entry.net === null; width: parent.width; hint: "Network name"; onAccepted: secret.input.forceActiveFocus(); onCancelled: { Wifi.chosen = ""; all.forceActiveFocus(); } }
                Field { id: secret; visible: entry.asks; width: parent.width; hint: entry.net === null ? "Password, if it has one" : "Password"; echoMode: eye.shown ? TextInput.Normal : TextInput.Password; onAccepted: if (go.enabled) entry.go(); onCancelled: { Wifi.chosen = ""; all.forceActiveFocus(); }
                    input.anchors.rightMargin: 44
                    Item {
                        id: eye
                        property bool shown: false
                        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                        width: 36; height: 36
                        Icon { anchors.centerIn: parent; name: eye.shown ? "eyeOff" : "eye"; size: 18; color: Theme.dim }
                        MouseArea { anchors.fill: parent; onClicked: eye.shown = !eye.shown }
                        onVisibleChanged: shown = false
                    }
                }
                Text { visible: Wifi.problem !== ""; text: Wifi.problem; color: "#ff8a5c"; font { family: Theme.font; pixelSize: 14 } }
                Row {
                    anchors.right: parent.right
                    spacing: 8
                    Choice { visible: entry.net?.known ?? false; text: "Forget"; onClicked: Wifi.forget(entry.net) }
                    Choice { visible: entry.here; text: "Disconnect"; onClicked: Wifi.leave(entry.net) }
                    Choice { id: go; visible: !entry.here && !entry.company; main: true; text: Wifi.joining ? "Connecting" : "Connect"
                        enabled: !Wifi.joining && (entry.net === null ? name.text !== "" : !entry.asks || secret.text.length > 4)
                        onClicked: entry.go() }
                }
            }
        }
    }
}
