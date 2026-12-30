import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

// The user menu: Wi-Fi, Bluetooth, sound, brightness and power.
// Escape or a click outside closes it.
Sheet {
    id: root
    open: Menu.on !== "" && Menu.on === screen?.name
    panelWidth: 372
    panelHeight: all.implicitHeight + 36
    fromX: centerX
    onDismissed: Menu.on = ""

    Column {
        id: all
        anchors { top: parent.top; topMargin: 18; left: parent.left; right: parent.right; leftMargin: 18; rightMargin: 18 }
        spacing: 16
        focus: true
        Keys.onEscapePressed: Menu.on = ""

        // ------------------------------------------------------ person
        Row {
            spacing: 14
            // On the right: every other setting, and the tabs of the top bar.
            Rectangle {
                parent: all.parent
                anchors { right: parent.right; rightMargin: 18 + tabsRow.implicitWidth + 24 + 8; top: parent.top; topMargin: 24 }
                width: 34; height: 34; radius: 12
                color: toMore.containsMouse ? Theme.active : "#14f7dcc0"
                Accessible.role: Accessible.Button
                Accessible.name: "All settings"
                Icon { anchors.centerIn: parent; name: "gear"; size: 17; color: Theme.ink }
                MouseArea { id: toMore; anchors.fill: parent; hoverEnabled: true; onClicked: { Menu.on = ""; Apps.activate("org.gnome.Settings"); } }
            }
            Rectangle {
                parent: all.parent
                anchors { right: parent.right; rightMargin: 18; top: parent.top; topMargin: 24 }
                width: tabsRow.implicitWidth + 24; height: 34; radius: 12
                color: toTabs.containsMouse ? Theme.active : "#14f7dcc0"
                Accessible.role: Accessible.Button
                Accessible.name: "Rename and manage the tabs"
                Row {
                    id: tabsRow
                    anchors.centerIn: parent; spacing: 8
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "tabs"; size: 17; color: Theme.ink }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: "Tabs"; color: Theme.ink; font { family: Theme.font; pixelSize: 14; weight: Font.Medium } }
                }
                MouseArea { id: toTabs; anchors.fill: parent; hoverEnabled: true; onClicked: Tabs.on = root.screen.name }
            }
            Item {
                width: 46; height: 46
                Rectangle {
                    anchors.fill: parent; radius: 23; color: Theme.on
                    Text { visible: face.status !== Image.Ready; anchors.centerIn: parent; text: Menu.person[0].toUpperCase(); color: Theme.glyph; font { family: Theme.font; pixelSize: 21; weight: Font.Medium } }
                }
                Image {
                    id: face
                    anchors.fill: parent
                    source: Menu.picture
                    sourceSize: Qt.size(92, 92)
                    fillMode: Image.PreserveAspectCrop
                    layer.enabled: true
                    layer.effect: MultiEffect { maskEnabled: true; maskSource: circle; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                }
                Rectangle { id: circle; anchors.fill: parent; radius: 23; visible: false; layer.enabled: true }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1
                Text { text: Menu.person; color: Theme.ink; font { family: Theme.font; pixelSize: 17; weight: Font.Medium } }
                Text {
                    readonly property var battery: UPower.displayDevice
                    visible: battery?.isLaptopBattery ?? false
                    text: (battery?.state === UPowerDeviceState.Charging ? "Charging, " : "Battery ") + Math.round((battery?.percentage ?? 0) * 100) + "%"
                    color: Theme.dim
                    font { family: Theme.font; pixelSize: 14 }
                }
            }
        }

        // ------------------------------------------ Wi-Fi and Bluetooth
        Row {
            spacing: 10
            Switch {
                icon: active ? "wifi" : "offline"; title: "Wi-Fi"; section: "wifi"
                active: Wifi.enabled
                detail: !active ? "Off" : Wifi.network?.name ?? "Not connected"
                onToggled: Wifi.turn(!Wifi.enabled)
            }
            Switch {
                icon: "bluetooth"; title: "Bluetooth"; section: "bluetooth"
                active: Menu.bluetoothOn
                detail: !active ? "Off" : Menu.gadget?.name ?? "On"
                onToggled: Menu.setBluetooth(!Menu.bluetoothOn)
            }
        }

        Row {
            spacing: 10
            Switch { icon: "plane"; title: "Airplane mode"; active: Air.on; detail: active ? "On" : "Off"; onToggled: Air.toggle() }
            Switch { icon: "desk"; title: "Screens"; active: Screens.other !== null && Screens.way !== "first"; detail: Screens.ways.find(w => w.id === Screens.way).name; onToggled: Screens.on = root.screen.name }
        }

        // ------------------------------------------------ the open list
        Rectangle {
            visible: Menu.section !== ""
            width: parent.width
            height: Math.min(236, Math.max(52, rows.implicitHeight + 12))
            radius: 16
            color: "#10f7dcc0"
            Flickable {
                id: list
                SmoothWheel { list: list; step: 80 }
                anchors { fill: parent; margins: 6 }
                contentHeight: rows.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: rows
                    width: parent.width
                    Text {
                        visible: !Menu.gadgets.length
                        width: parent.width; height: 40
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        text: Menu.bluetoothOn ? "Looking for devices" : "Bluetooth is off"
                        color: Theme.dim
                        font { family: Theme.font; pixelSize: 14 }
                    }
                    Repeater {
                        model: Menu.section === "bluetooth" && Menu.bluetoothOn ? Menu.gadgets : []
                        Line {
                            required property var modelData
                            icon: "bluetooth"
                            title: modelData.name
                            detail: modelData.connected ? (modelData.batteryAvailable ? Math.round(modelData.battery * 100) + "%" : "Connected") : modelData.pairing ? "Pairing" : modelData.paired ? "Paired" : ""
                            chosen: modelData.connected
                            onClicked: Menu.useGadget(modelData)
                        }
                    }
                }
            }
        }

        // ----------------------------------------- sound and brightness
        Column {
            width: parent.width
            spacing: 6
            Slider {
                readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
                width: parent.width
                label: "Sound"
                icon: !audio || audio.muted ? "mute" : "sound"
                most: Sound.most
                level: audio?.muted ? 0 : Math.min(most, audio?.volume ?? 0)
                onMoved: to => { if (audio) { audio.muted = false; audio.volume = to; } }
                onIconClicked: if (audio) audio.muted = !audio.muted
                PwObjectTracker { objects: [Pipewire.defaultAudioSink] }
            }
            Slider {
                visible: Menu.brightest > 0
                width: parent.width
                label: "Brightness"
                icon: "sun"
                level: Menu.brightness
                onMoved: to => Menu.setBrightness(to)
            }
        }

        // ------------------------------------------------------- power
        Grid {
            columns: 3
            spacing: 8
            Act { icon: "lock"; title: "Lock"; what: "lock" }
            Act { icon: "moon"; title: "Sleep"; what: "sleep" }
            Act { icon: "snow"; title: "Hibernate"; what: "hibernate"; ready: Menu.canHibernate }
            Act { icon: "logout"; title: "Log out"; what: "logout"; ask: true }
            Act { icon: "restart"; title: "Restart"; what: "restart"; ask: true }
            Act { icon: "power"; title: "Shut down"; what: "off"; ask: true }
        }
    }

    // On/off with a small arrow that opens the list.
    component Switch: Rectangle {
        id: sw
        property alias icon: pic.name
        property string title
        property string detail
        property string section
        property bool active: false
        signal toggled
        width: 163; height: 58; radius: 16
        color: active ? Theme.on : "#14f7dcc0"
        Rectangle { anchors.fill: parent; radius: 16; color: Theme.hover; visible: flip.containsMouse }
        Icon { id: pic; x: 14; anchors.verticalCenter: parent.verticalCenter; size: 21; color: sw.active ? Theme.glyph : Theme.dim }
        Column {
            anchors { left: pic.right; leftMargin: 11; right: arrow.visible ? arrow.left : parent.right; rightMargin: arrow.visible ? 0 : 10; verticalCenter: parent.verticalCenter }
            Text { text: sw.title; color: Theme.ink; font { family: Theme.font; pixelSize: 15; weight: Font.Medium } }
            Text { width: parent.width; elide: Text.ElideRight; text: sw.detail; color: sw.active ? "#e8cdb5" : Theme.dim; font { family: Theme.font; pixelSize: 13 } }
        }
        MouseArea { id: flip; anchors.fill: parent; hoverEnabled: true; onClicked: sw.toggled() }
        Rectangle {
            id: arrow
            visible: sw.section !== ""
            anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
            width: 30; height: 46; radius: 11
            color: more.containsMouse ? Theme.active : "transparent"
            Icon { anchors.centerIn: parent; name: "down1"; size: 18; rotation: Menu.section === sw.section ? 180 : 0; color: Theme.ink }
            MouseArea { id: more; anchors.fill: parent; hoverEnabled: true; onClicked: { if (sw.section === "wifi") Wifi.on = root.screen.name; else Menu.section = Menu.section === sw.section ? "" : sw.section; } }
        }
    }

    component Line: Rectangle {
        id: line
        property alias icon: mark.name
        property alias faint: mark.faint
        property string title
        property string detail
        property bool chosen: false
        signal clicked
        width: parent?.width ?? 0; height: 40; radius: 11
        color: pick.containsMouse ? Theme.hover : "transparent"
        Icon { id: mark; property bool faint: false; x: 10; anchors.verticalCenter: parent.verticalCenter; size: 18; color: line.chosen ? Theme.copper : faint ? "#75675d" : Theme.ink }
        Text { anchors { left: mark.right; leftMargin: 11; right: note.left; rightMargin: 10; verticalCenter: parent.verticalCenter } elide: Text.ElideRight; textFormat: Text.PlainText; text: line.title; color: Theme.ink; font { family: Theme.font; pixelSize: 15 } }
        Text { id: note; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } text: line.detail; color: line.chosen ? Theme.copper : Theme.dim; font { family: Theme.font; pixelSize: 13 } }
        MouseArea { id: pick; anchors.fill: parent; hoverEnabled: true; onClicked: line.clicked() }
    }

    // Closing everything takes a second click, so a slip does no harm.
    component Act: Rectangle {
        id: act
        property alias icon: sign.name
        property string title
        property string what
        property bool ask: false
        property bool ready: true
        property bool sure: false
        width: 106; height: 70; radius: 16
        opacity: ready ? 1 : 0.42
        color: sure ? Theme.copper : hit.containsMouse && ready ? Theme.active : "#14f7dcc0"
        Accessible.role: Accessible.Button
        Accessible.name: title
        Icon { id: sign; anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 13 } size: 22; color: act.sure ? "#1b1613" : Theme.ink }
        Text { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 10 } text: act.sure ? "Click again" : act.title; color: act.sure ? "#1b1613" : Theme.ink; font { family: Theme.font; pixelSize: 14; weight: act.sure ? Font.DemiBold : Font.Normal } }
        MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; enabled: act.ready; onClicked: { if (act.ask && !act.sure) { act.sure = true; calm.restart(); } else { act.sure = false; Menu.run(act.what); } } }
        Timer { id: calm; interval: 3500; onTriggered: act.sure = false }
        onVisibleChanged: sure = false
    }
}
