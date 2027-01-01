import QtQuick
import Quickshell

// Speakers, microphone and the volume of each app.
Sheet {
    id: root
    open: Sound.on !== "" && Sound.on === screen?.name
    panelWidth: 372
    panelHeight: Math.min(all.implicitHeight + 36, 780)
    fromX: centerX
    onDismissed: Sound.on = ""
    onOpenChanged: if (open) { all.forceActiveFocus(); page.contentY = 0; }

    Flickable {
        id: page
        SmoothWheel { list: page }
        anchors.fill: parent
        contentHeight: all.implicitHeight + 36
        interactive: false
        clip: true
        Column {
            id: all
            x: 18; y: 18
            width: parent.width - 36
            spacing: 20
            focus: true
            Keys.onEscapePressed: Sound.on = ""

            Column {
                width: parent.width; spacing: 6
                Title { text: "Sound" }
                Level { node: Sound.speaker; label: "Speaker volume"; most: Sound.most }
                // Lifts quiet sound by itself.
                Item {
                    width: parent.width; height: 48
                    Column {
                        anchors { left: parent.left; leftMargin: 14; right: lift.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        Text { width: parent.width; elide: Text.ElideRight; text: "Louder sound"; color: Theme.ink; font { family: Theme.font; pixelSize: 15 } }
                        Text { width: parent.width; elide: Text.ElideRight; text: "Lifts quiet sound by itself"; color: Theme.dim; font { family: Theme.font; pixelSize: 14 } }
                    }
                    Toggle { id: lift; anchors { right: parent.right; verticalCenter: parent.verticalCenter } Accessible.name: "Louder sound"; on: Sound.louder; onToggled: Sound.setLouder(!on) }
                }
                Repeater {
                    model: ScriptModel { values: Sound.outputs }
                    Device { chosen: modelData === Sound.speaker; onClicked: Sound.useSpeaker(modelData) }
                }
            }
            Column {
                width: parent.width; spacing: 6
                Title { text: "Microphone" }
                Level { node: Sound.mic; label: "Microphone volume"; iconOn: "mic"; iconOff: "micOff" }
                // Moves while it hears you.
                Row {
                    visible: Sound.mic !== null
                    x: 46; spacing: 3
                    opacity: Sound.mic?.audio?.muted ? 0.35 : 1
                    Repeater { model: 32; Rectangle { required property int index; width: 5; height: 5; radius: 2.5; color: Sound.heard * 32 > index + 0.5 ? Theme.copper : "#24f7dcc0" } }
                }
                Item { width: 1; height: 2 }
                Repeater {
                    model: ScriptModel { values: Sound.inputs }
                    Device { chosen: modelData === Sound.mic; onClicked: Sound.useMic(modelData) }
                }
                Text { visible: Sound.listeners.length > 0; width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; topPadding: 4; text: "In use by " + Sound.listeners.join(", "); color: Theme.accent; font { family: Theme.font; pixelSize: 14 } }
            }
            Column {
                visible: Sound.players.length > 0
                width: parent.width; spacing: 6
                Title { text: "Apps" }
                Repeater {
                    model: ScriptModel { values: Sound.players }
                    Column {
                        id: player
                        required property var modelData
                        readonly property string what: Sound.playing(modelData)
                        width: all.width
                        Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; topPadding: 4; text: Sound.app(player.modelData) + (player.what ? ": " + player.what : ""); color: Theme.ink; font { family: Theme.font; pixelSize: 15 } }
                        Level { node: player.modelData; label: "Volume of " + Sound.app(player.modelData) }
                    }
                }
            }
        }
    }

    component Title: Text { color: Theme.cream; font { family: Theme.font; pixelSize: 19; weight: Font.DemiBold } }
    // The icon mutes.
    component Level: Slider {
        property var node
        property string iconOn: "sound"
        property string iconOff: "mute"
        readonly property var audio: node?.audio ?? null
        width: parent?.width ?? 0
        enabled: audio !== null
        icon: !audio || audio.muted ? iconOff : iconOn
        level: !audio || audio.muted ? 0 : Math.min(most, audio.volume)
        onMoved: to => { audio.muted = false; audio.volume = to; }
        onIconClicked: audio.muted = !audio.muted
    }
    component Device: Rectangle {
        id: dev
        required property var modelData
        property bool chosen
        signal clicked
        width: parent?.width ?? 0; height: 40; radius: 12
        color: chosen ? "#1af7dcc0" : hit.containsMouse ? "#0df7dcc0" : "transparent"
        Accessible.role: Accessible.RadioButton
        Accessible.name: name.text
        Text { id: name; anchors { left: parent.left; leftMargin: 14; right: tick.left; rightMargin: 10; verticalCenter: parent.verticalCenter } elide: Text.ElideRight; text: Sound.label(dev.modelData); color: Theme.ink; font { family: Theme.font; pixelSize: 15 } }
        Icon { id: tick; visible: dev.chosen; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } name: "done"; size: 18; color: Theme.copper }
        MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; onClicked: dev.clicked() }
    }
}
