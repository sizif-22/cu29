import QtQuick
import Quickshell
import Quickshell.Wayland

// Small and centered: workspaces, the time, Wi-Fi, sound, battery and the user menu.
PanelWindow {
    id: bar
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "cu29-bar"
    anchors.top: true
    property bool filled: false     // a window covers the whole screen
    property Edge edge
    // Gone behind a maximized window, back while the pointer is at the screen edge.
    visible: !filled || edge.peek
    margins.top: 8
    // Where the menu hangs: the middle of the user button, on the screen.
    readonly property real menuX: place(person)
    readonly property real clockX: screen.width / 2
    readonly property real wifiX: place(wifi)
    readonly property real soundX: place(sound)
    function place(button) { return (screen.width - width) / 2 + 4 + (button.parent?.x ?? 0) + button.x + button.width / 2; }
    function flip(panel) { panel.on = panel.on === screen.name ? "" : screen.name; }
    exclusiveZone: filled ? 0 : 28
    implicitHeight: 34
    // Both sides are as wide as the wider one, so the clock is always in the middle of the screen.
    // The narrower side spreads out to fill its half, so the spaces stay even.
    readonly property real side: Math.ceil(Math.max(bare ? natural(left, 0) + 8 : natural(left, 2), natural(right, 0) + 8))
    // Where the tabs are, for the window manager: an app dragged onto one goes there.
    readonly property string spots: shown(left).filter(c => c.modelData)
        .map(c => [screen?.name, c.modelData.name, Math.round((screen.width - width) / 2 + 4 + left.x + c.x), Math.round(c.width)].join(" ") + "\n").join("")
    onSpotsChanged: if (screen) Tabs.place(screen.name, spots)
    // A screen without tabs has Wi-Fi, sound and microphone on the left instead, so both halves are in use.
    readonly property bool bare: Niri.workspaces.length > 0 && tabs.count === 0
    onBareChanged: arrange()
    // What comes and goes stays hidden until the moving is done: Qt never draws an item that appears in the frame it is moved in.
    property bool still: false
    Timer { id: rest; interval: 50; running: true; onTriggered: bar.still = true }
    function arrange() {
        still = false;
        rest.restart();
        const all = [wifi, sound, mic, arabic, power, person];
        for (const b of all) b.parent = null;       // a row keeps the order in which they come
        all.forEach((b, i) => b.parent = bare && i < 3 ? left : right);
    }
    // Without tabs the room that is left goes around the buttons, not only between them.
    function around(row) { return bare ? Math.max(0, side - 8 - natural(row, 0)) / (shown(row).length + 1) : 0; }
    function shown(row) { return [...row.children].filter(c => c.visible && c.width > 0); }
    function natural(row, gap) { const all = shown(row); return all.reduce((sum, c) => sum + c.width, 0) + gap * Math.max(0, all.length - 1); }
    function gap(row, least) { if (bare) return around(row); const n = shown(row).length - 1, room = side - (row === right ? 8 : 0) - natural(row, least); return n > 0 ? least + room / n : least; }
    implicitWidth: 2 * (side + Math.ceil(time.width / 2) + 8)
    color: "transparent"

    Rectangle { anchors.fill: parent; radius: 12; color: Theme.glass }
    HoverHandler { onHoveredChanged: bar.edge.inside = hovered }

    Item {
        anchors { fill: parent; leftMargin: 4; rightMargin: 4 }

        Row {
            id: left
            anchors { left: parent.left; leftMargin: bar.bare ? 4 + bar.around(left) : 0; verticalCenter: parent.verticalCenter }
            spacing: bar.gap(left, 2)
            Repeater {
                id: tabs
                // Only the first few, in the order of the tabs panel.
                model: Tabs.list.slice(0, Tabs.shown).map(t => Niri.workspaces.find(w => w.name === t.id && w.output === bar.screen?.name)).filter(w => w)
                Rectangle {
                    id: tab
                    required property var modelData
                    height: 26; radius: 8
                    width: name.implicitWidth + 22
                    color: modelData.is_active ? Theme.active : hover.containsMouse ? Theme.hover : "transparent"
                    Text {
                        id: name
                        anchors.centerIn: parent
                        text: Tabs.label(tab.modelData.name)
                        color: tab.modelData.is_urgent ? Theme.accent : tab.modelData.is_active ? Theme.ink : Theme.dim
                        font { family: Theme.font; pixelSize: 14; weight: Font.Medium }
                    }
                    MouseArea { id: hover; anchors.fill: parent; hoverEnabled: true; onClicked: Niri.focus(tab.modelData) }
                }
            }
        }
        // The time opens the day: weather, prayers, calendar, meetings and mail. A dot means unread mail.
        Rectangle {
            id: time
            anchors.centerIn: parent
            height: 26; radius: 8
            width: digits.implicitWidth + 20
            color: Day.on === bar.screen?.name ? Theme.active : press.containsMouse ? Theme.hover : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: "Calendar, weather and mail"
            Text {
                id: digits
                anchors.centerIn: parent
                text: Qt.formatDateTime(clock.date, "HH:mm")
                color: Theme.ink
                font { family: Theme.font; pixelSize: 14; weight: Font.Medium; features: ({ "tnum": 1 }) }
            }
            Rectangle { visible: Day.unread > 0; x: parent.width - 9; y: 4; width: 5; height: 5; radius: 2.5; color: Theme.accent }
            MouseArea { id: press; anchors.fill: parent; hoverEnabled: true; onClicked: Day.on = Day.on === bar.screen.name ? "" : bar.screen.name }
        }
        Row {
            id: right
            anchors { right: parent.right; rightMargin: 4 + bar.around(right); verticalCenter: parent.verticalCenter }
            spacing: bar.gap(right, 0)
            StatusButton {
                id: wifi
                readonly property bool online: Wifi.online
                icon: Air.on ? "plane" : online ? "wifi" : "offline"
                trouble: !online && !Air.on
                tip: held ? "" : Air.on ? "Airplane mode" : !online ? "Offline" : Wifi.network?.name ?? "Connected"
                held: Wifi.on === bar.screen?.name
                onClicked: bar.flip(Wifi)
            }
            StatusButton {
                // Click opens the panel, scroll changes the volume.
                id: sound
                readonly property var audio: Sound.speaker?.audio ?? null
                icon: !audio || audio.muted ? "mute" : "sound"
                held: Sound.on === bar.screen?.name
                tip: held ? "" : !audio ? "No sound" : audio.muted ? "Muted" : "Sound " + Math.round(audio.volume * 100) + "%"
                onClicked: bar.flip(Sound)
                onScrolled: direction => { if (audio) audio.volume = Math.max(0, Math.min(Sound.most, audio.volume + direction * 0.05)); }
            }
            // Only while the microphone is off.
            StatusButton {
                id: mic
                visible: bar.still && (Sound.mic?.audio?.muted ?? false)
                icon: "micOff"
                tip: "Microphone is off. Click to turn it on."
                onClicked: Sound.mic.audio.muted = false
            }
            // Only while typing Arabic. A click goes back to English.
            Rectangle {
                id: arabic
                visible: bar.still && Niri.arabic
                width: 28; height: 26; radius: 8
                color: tongue.containsMouse ? Theme.hover : "transparent"
                Accessible.role: Accessible.Button
                Accessible.name: "Typing Arabic. Click for English."
                Text { anchors { centerIn: parent; verticalCenterOffset: -2 } text: "ع"; color: Theme.ink; font { family: Theme.font; pixelSize: 16; weight: Font.Medium } }
                MouseArea { id: tongue; anchors.fill: parent; hoverEnabled: true; onClicked: Quickshell.execDetached(["niri", "msg", "action", "switch-layout", "0"]) }
            }
            Battery { id: power; visible: bar.still && Power.present }
            StatusButton {
                id: person
                icon: "user"
                tip: Menu.on === bar.screen?.name ? "" : "Menu"
                held: Menu.on === bar.screen?.name
                onClicked: { Menu.section = ""; bar.flip(Menu); }
            }
        }
    }
    // Beside the bar: counts down to a prayer that is near, and says when it is time. Click hides it.
    PanelWindow {
        screen: bar.screen
        visible: bar.visible && Day.near !== null && Day.near.id !== Day.hidden && !Island.current?.prayer
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "cu29-prayer"
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; left: true }
        margins { top: 8; left: Math.round((bar.screen.width + bar.width) / 2) + 6 }
        implicitWidth: near.width + 24; implicitHeight: 34
        color: "transparent"
        Rectangle {
            anchors.fill: parent; radius: 12
            color: hide.containsMouse ? Qt.lighter(Theme.on, 1.15) : Theme.on
            Accessible.role: Accessible.Button
            Accessible.name: "Hide the prayer reminder"
            Row {
                id: near
                anchors.centerIn: parent
                spacing: 6
                Icon { anchors.verticalCenter: parent.verticalCenter; name: "mosque"; size: 16; color: Theme.glyph }
                Text { anchors.verticalCenter: parent.verticalCenter; text: (Day.near?.name ?? "") + " " + (Day.near?.now ? "now" : Day.span(Day.near?.left ?? 0)); color: Theme.glyph; font { family: Theme.font; pixelSize: 14; weight: Font.Medium; features: ({ "tnum": 1 }) } }
            }
            MouseArea { id: hide; anchors.fill: parent; hoverEnabled: true; onClicked: Day.hidden = Day.near.id }
        }
    }
    Tip {
        readonly property var over: [wifi, sound, mic, power, person].find(b => b.hovered) ?? null
        screen: bar.screen
        distance: 50
        centerX: over ? (bar.screen.width - bar.width) / 2 + over.mapToItem(null, over.width / 2, 0).x : 0
        text: over?.tip ?? ""
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }
}
