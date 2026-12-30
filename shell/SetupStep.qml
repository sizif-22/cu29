import QtQuick

// One step of a setup: a line that says what it does, and its choices when it is open.
Rectangle {
    id: root
    property int at: 0
    property string setup
    property var its: null
    property bool open: false
    readonly property string kind: its?.kind ?? ""
    signal picked
    signal shifted(int by)
    signal dropped
    signal finished
    function put(parts) { Setups.changeStep(setup, at, parts); }
    height: 52 + (open ? body.implicitHeight + 18 : 0); radius: 15; clip: true
    color: open ? "#1cf7dcc0" : over.containsMouse ? "#1cf7dcc0" : "#10f7dcc0"
    Behavior on height { NumberAnimation { duration: 220 * Island.pace; easing.type: Easing.OutCubic } }

    MouseArea { id: over; width: parent.width; height: 52; hoverEnabled: true; onClicked: root.picked(); Accessible.role: Accessible.Button; Accessible.name: name.text + ": " + what.text }
    Icon { x: 16; y: 16; name: root.its ? Setups.glyph(root.its) : ""; size: 20; color: Theme.cream }
    Text { id: name; x: 50; y: 16; text: root.its ? Setups.kindOf(root.its).name : ""; color: Theme.cream; font { family: Theme.font; pixelSize: 15; weight: Font.DemiBold } }
    Text { id: what; anchors { left: name.right; leftMargin: 11; right: tools.left; rightMargin: 8 } y: 16; elide: Text.ElideRight; textFormat: Text.PlainText; text: root.its ? Setups.say(root.its) : ""; color: Theme.dim; font { family: Theme.font; pixelSize: 15 } }
    Row {
        id: tools
        anchors { right: parent.right; rightMargin: 8 }
        y: 8
        Tiny { icon: "down1"; turn: 180; tip: "Move up"; enabled: root.at > 0; onClicked: root.shifted(-1) }
        Tiny { icon: "down1"; tip: "Move down"; enabled: root.at < (Setups.find(root.setup)?.steps.length ?? 0) - 1; onClicked: root.shifted(1) }
        Tiny { icon: "x"; tip: "Remove this step"; onClicked: root.dropped() }
    }

    Loader {
        id: body
        x: 16; y: 54; width: parent.width - 32
        active: root.open && root.its !== null
        sourceComponent: Column {
            spacing: 11
            // ------------------------------------------------ Zen
            Flow {
                visible: root.kind === "zen"; width: parent.width; spacing: 6
                Chip { text: "Space used last"; on: !root.its?.space; onClicked: root.put({ space: "" }) }
                Repeater { model: root.kind === "zen" ? Setups.spaces : []; Chip { required property var modelData; text: modelData.name; on: root.its?.space === modelData.name; onClicked: root.put({ space: modelData.name }) } }
            }
            Line { visible: root.kind === "zen"; key: "links"; hint: "Links to open, with a space between them" }
            // -------------------------------------------- meeting
            Line { visible: root.kind === "meeting"; key: "words"; hint: "Words in the meeting's title, like standup" }
            Flow {
                visible: root.kind === "meeting"; width: parent.width; spacing: 6
                Chip { text: "Open it right away"; on: root.its?.when !== "before"; onClicked: root.put({ when: "now" }) }
                Chip { text: "Wait until 5 min before"; on: root.its?.when === "before"; onClicked: root.put({ when: "before" }) }
            }
            // --------------------------------------------- folder
            Flow {
                visible: root.kind === "rscode"; width: parent.width; spacing: 6
                Repeater { model: root.kind === "rscode" ? Setups.folders : []; Chip { required property string modelData; glyph: "files"; text: Setups.base(modelData); on: root.its?.folder === modelData; onClicked: root.put({ folder: modelData }) } }
            }
            Line { visible: ["rscode", "files", "terminal"].includes(root.kind); key: "folder"; hint: root.kind === "terminal" ? "Folder to start in, or empty for Home" : "Folder, like ~/Documents" }
            Line { visible: root.kind === "terminal"; key: "command"; hint: "Command to run, or empty" }
            // ---------------------------------------------- Slack
            Row {
                visible: root.kind === "slack" && Prefs.slack; spacing: 12
                Toggle { on: root.its?.active !== false; onToggled: root.put({ active: !on }) }
                Text { height: 26; verticalAlignment: Text.AlignVCenter; text: "Set me active"; color: Theme.ink; font { family: Theme.font; pixelSize: 15 } }
                Choice { visible: !Slack.linked; height: 28; text: "Connect Slack first"; onClicked: { Setups.on = ""; Slack.connectIt(); } }
            }
            // ------------------------------------------------ app
            Field { id: seek; visible: root.kind === "app"; width: parent.width; hint: "Search your apps"; onAccepted: if (apps.found[0]) { root.put({ app: apps.found[0].id }); text = ""; } onCancelled: root.finished() }
            Flow {
                id: apps
                readonly property var found: root.kind !== "app" ? [] : seek.text.trim() ? Apps.all.filter(e => Apps.label(e).toLowerCase().includes(seek.text.trim().toLowerCase())).slice(0, 8)
                    : Apps.pinned.map(id => Apps.all.find(e => e.id === id)).filter(e => e).slice(0, 8)
                visible: root.kind === "app"; width: parent.width; spacing: 6
                Repeater { model: apps.found; Chip { required property var modelData; glyph: Apps.glyphs[modelData.id] ?? "grid"; text: Apps.label(modelData); on: root.its?.app === modelData.id; onClicked: root.put({ app: modelData.id }) } }
            }
            // ------------------------------------- where it goes
            Flow {
                visible: root.kind !== "meeting"; width: parent.width; spacing: 6
                Text { height: 34; rightPadding: 6; verticalAlignment: Text.AlignVCenter; text: "Goes to"; color: Theme.dim; font { family: Theme.font; pixelSize: 14 } }
                Chip { text: "Where it is"; on: !root.its?.tab; onClicked: root.put({ tab: "" }) }
                Repeater { model: Tabs.list; Chip { required property var modelData; text: modelData.label; on: root.its?.tab === modelData.id; onClicked: root.put({ tab: modelData.id }) } }
            }
        }
    }

    component Line: Field {
        property string key
        width: parent?.width ?? 0
        readonly property string saved: root.its?.[key] ?? ""
        onSavedChanged: if (!input.activeFocus) text = saved
        Component.onCompleted: text = saved
        input.onTextEdited: if (visible) root.put({ [key]: text.trim() })
        onAccepted: root.finished()
        onCancelled: root.finished()
    }
    component Tiny: Rectangle {
        property alias icon: sign.name
        property alias turn: sign.rotation
        property string tip
        signal clicked
        width: 32; height: 36; radius: 10; opacity: enabled ? 1 : 0.25
        color: mouse.containsMouse ? Theme.active : "transparent"
        Accessible.role: Accessible.Button
        Accessible.name: tip
        Icon { id: sign; anchors.centerIn: parent; size: 16; color: Theme.ink }
        MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: parent.clicked() }
    }
}
