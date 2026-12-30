import QtQuick
import Quickshell
import Quickshell.Wayland

// The song that plays, to the left of the bar. Click opens the player, right click hides it until something plays again.
PanelWindow {
    id: pill
    property var bar
    screen: bar.screen
    visible: bar.visible && Media.shown && room >= 200
    readonly property real room: (bar.screen?.width ?? 1920) / 2 - bar.width / 2 - 18
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "cu29-media"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; right: true }
    margins { top: 8; right: Math.round((bar.screen.width + bar.width) / 2) + 6 }
    implicitWidth: line.width + 10; implicitHeight: 34
    color: "transparent"

    Rectangle {
        anchors.fill: parent; radius: 12
        color: Theme.glass
        // Makes way for a message, which is wider than the bar.
        opacity: Island.current && Island.screen === pill.screen?.name ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 160 } }
        Rectangle { anchors { fill: parent; margins: 4 } radius: 8; color: Media.on === pill.screen?.name ? Theme.active : press.containsMouse ? Theme.hover : "transparent" }
        MouseArea {
            id: press
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: e => { if (e.button === Qt.RightButton) { Media.on = ""; Media.away = true; } else Media.on = Media.on === pill.screen.name ? "" : pill.screen.name; }
            Accessible.role: Accessible.Button
            Accessible.name: "Playing: " + Media.title
        }
        Row {
            id: line
            anchors { left: parent.left; leftMargin: 5; verticalCenter: parent.verticalCenter }
            spacing: 8
            Disc { width: 26; height: 26; still: !pill.visible; anchors.verticalCenter: parent.verticalCenter }
            Text {
                id: name
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 190, pill.room - by.width - 140)
                elide: Text.ElideRight; textFormat: Text.PlainText; horizontalAlignment: Text.AlignLeft
                text: Media.title
                color: Media.playing ? Theme.ink : Theme.dim
                font { family: Theme.font; pixelSize: 14; weight: Font.Medium }
            }
            Text {
                id: by
                visible: text !== ""
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 110)
                elide: Text.ElideRight; textFormat: Text.PlainText; horizontalAlignment: Text.AlignLeft
                text: Media.artist
                color: Theme.dim
                font { family: Theme.font; pixelSize: 14 }
            }
            Row {
                anchors.verticalCenter: parent.verticalCenter
                StatusButton { id: back; visible: Media.player?.canGoPrevious ?? false; icon: "skipBack"; tip: Media.tipBack; onClicked: Media.previous() }
                StatusButton { id: play; icon: Media.playing ? "pause" : "play"; tip: Media.tipPlay; onClicked: Media.toggle() }
                StatusButton { id: skip; visible: Media.player?.canGoNext ?? false; icon: "skip"; tip: Media.tipNext; onClicked: Media.next() }
            }
        }
    }
    // The buttons say what they do. The rest shows the whole name, when it does not fit.
    Tip {
        readonly property var over: [back, play, skip].find(b => b.hovered) ?? null
        screen: pill.screen
        distance: 50
        centerX: pill.screen.width - pill.margins.right - pill.width + (over ? over.mapToItem(null, over.width / 2, 0).x : pill.width / 2)
        text: Media.on === pill.screen.name || !pill.visible ? "" : over ? over.tip : press.containsMouse && (name.truncated || by.truncated) ? Media.song : ""
    }
}
