import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

// Which screens to use. Super + P opens it and walks on, arrows and Enter, or a click. Escape closes it.
Scope {
    id: root
    property var screen
    readonly property bool open: Screens.on !== "" && Screens.on === screen?.name
    readonly property real pace: Island.pace
    property bool alive: false
    property bool grown: false
    onOpenChanged: { if (open) { leave.stop(); alive = true; grow.start(); } else { grow.stop(); grown = false; leave.restart(); } }
    Timer { id: grow; interval: 30; onTriggered: { root.grown = true; all.forceActiveFocus(); } }
    Timer { id: leave; interval: 220 * root.pace; onTriggered: root.alive = false }

    PanelWindow {
        id: win
        screen: root.screen
        visible: root.alive
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "cu29-screens"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        mask: Region { item: root.open ? shade : null }
        Rectangle {
            id: shade
            anchors.fill: parent; color: "#70000000"; opacity: root.grown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 200 * root.pace } }
            MouseArea { anchors.fill: parent; onClicked: Screens.on = "" }
        }
        RectangularShadow { anchors.fill: card; radius: card.radius; blur: 44; offset.y: 14; color: "#a0000000"; opacity: card.opacity; scale: card.scale }
        Rectangle {
            id: card
            anchors.centerIn: parent
            width: 640; height: all.implicitHeight + 48; radius: 24
            color: "#fa1f1916"; clip: true
            opacity: root.grown ? 1 : 0; scale: root.grown ? 1 : 0.92
            Behavior on height { enabled: root.grown; NumberAnimation { duration: 240 * root.pace; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: (root.grown ? 160 : 130) * root.pace } }
            Behavior on scale { NumberAnimation { duration: (root.grown ? 340 : 180) * root.pace; easing.type: root.grown ? Easing.OutBack : Easing.InCubic; easing.overshoot: 0.9 } }
            MouseArea { anchors.fill: parent }
            Column {
                id: all
                x: 24; y: 24; width: parent.width - 48; spacing: 18
                focus: true
                Keys.onEscapePressed: Screens.on = ""
                Keys.onLeftPressed: if (Screens.other) Screens.mark = Math.max(0, Screens.mark - 1)
                Keys.onRightPressed: if (Screens.other) Screens.mark = Math.min(3, Screens.mark + 1)
                Keys.onReturnPressed: Screens.choose(Screens.ways[Screens.mark].id)
                Keys.onEnterPressed: Screens.choose(Screens.ways[Screens.mark].id)
                Column {
                    spacing: 4
                    Text { text: "Screens"; color: Theme.cream; font { family: Theme.font; pixelSize: 20; weight: Font.DemiBold } }
                    Text { width: all.width; elide: Text.ElideRight; textFormat: Text.PlainText; color: Theme.dim; font { family: Theme.font; pixelSize: 15 }
                        text: Screens.other ? Screens.other.name + (Screens.other.mode ? ", " + Screens.other.mode : "") : "No second screen is connected. Plug one in and it works side by side." }
                }
                Row {
                    spacing: 10
                    Repeater {
                        model: Screens.ways
                        Rectangle {
                            id: tile
                            required property var modelData
                            required property int index
                            readonly property bool used: Screens.way === modelData.id
                            readonly property bool can: Screens.other !== null || modelData.id === "first"
                            width: (all.width - 30) / 4; height: 124; radius: 17
                            opacity: can ? 1 : 0.35
                            color: used ? Theme.on : over.containsMouse && can ? "#24f7dcc0" : "#12f7dcc0"
                            border { width: Screens.mark === index && Screens.other ? 2 : 0; color: Theme.copper }
                            Behavior on color { ColorAnimation { duration: 160 } }
                            Accessible.role: Accessible.RadioButton
                            Accessible.name: modelData.name
                            Item {
                                id: art
                                readonly property color line: tile.used ? Theme.glyph : Theme.cream
                                anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 24 }
                                width: 92; height: 42
                                // The laptop on the left, the second screen on the right. A filled one is in use.
                                Rectangle { x: 2; y: 12; width: 38; height: 25; radius: 4; color: tile.modelData.id !== "second" ? art.line : "transparent"; border { width: 2; color: art.line } opacity: tile.modelData.id === "second" ? 0.4 : 1 }
                                Rectangle { x: 0; y: 39; width: 42; height: 3; radius: 1.5; color: art.line; opacity: tile.modelData.id === "second" ? 0.4 : 1 }
                                Rectangle { x: 48; y: 2; width: 44; height: 31; radius: 4; color: tile.modelData.id === "mirror" || tile.modelData.id === "second" ? art.line : tile.modelData.id === "extend" ? Theme.copper : "transparent"; border { width: 2; color: tile.modelData.id === "extend" ? Theme.copper : art.line } opacity: tile.modelData.id === "first" ? 0.4 : 1 }
                                Rectangle { x: 62; y: 38; width: 16; height: 4; radius: 2; color: tile.modelData.id === "extend" ? Theme.copper : art.line; opacity: tile.modelData.id === "first" ? 0.4 : 1 }
                            }
                            Text { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 18 } text: tile.modelData.name; color: tile.used ? Theme.glyph : Theme.ink; font { family: Theme.font; pixelSize: 15; weight: Font.Medium } }
                            MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; onClicked: if (Screens.other) Screens.choose(tile.modelData.id) }
                        }
                    }
                }
                Grid {
                    visible: Screens.way === "extend" && Screens.other !== null
                    columns: 2; columnSpacing: 14; rowSpacing: 9; verticalItemAlignment: Grid.AlignVCenter
                    Text { text: "The second one stands"; color: Theme.dim; font { family: Theme.font; pixelSize: 14 } }
                    Row { spacing: 6; Repeater { model: [["left", "On the left"], ["above", "Above"], ["right", "On the right"]]; Chip { required property var modelData; text: modelData[1]; on: Screens.kept.side === modelData[0]; onClicked: Screens.choose("extend", { side: modelData[0] }) } } }
                    Text { text: "Size of things on it"; color: Theme.dim; font { family: Theme.font; pixelSize: 14 } }
                    Row { spacing: 6; Repeater { model: [1, 1.25, 1.5, 2]; Chip { required property var modelData; text: modelData * 100 + "%"; on: Screens.kept.scale === modelData; onClicked: Screens.choose("extend", { scale: modelData }) } } }
                }
            }
        }
    }
}
