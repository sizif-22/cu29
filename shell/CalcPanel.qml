import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

// A small calculator that floats: drag it by its top, and it stays while you work in other windows.
// Type or click. A click on the result copies it. Escape clears, then closes.
Scope {
    id: root
    property var screen
    readonly property bool open: Calc.on !== "" && Calc.on === screen?.name
    readonly property real pace: Island.pace
    property bool alive: false
    property bool grown: false
    onOpenChanged: { if (open) { leave.stop(); win.put(); alive = true; grow.start(); } else { grow.stop(); grown = false; leave.restart(); } }
    Timer { id: grow; interval: 30; onTriggered: { root.grown = true; keys.forceActiveFocus(); } }
    Timer { id: leave; interval: 200 * root.pace; onTriggered: root.alive = false }

    PanelWindow {
        id: win
        screen: root.screen
        visible: root.alive
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "cu29-calc"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        mask: Region { item: place }
        // Where it was left, inside the screen. The first time: on the right, above the dock.
        function put() {
            const w = root.screen?.width ?? 1920, h = root.screen?.height ?? 1080, at = Calc.place;
            place.x = Math.round(Math.max(8, Math.min(w - place.width - 8, at.x < 0 ? w - place.width - 32 : at.x)));
            place.y = Math.round(Math.max(8, Math.min(h - place.height - 8, at.x < 0 ? h - place.height - 116 : at.y)));
        }
        Item { id: place; width: card.width; height: card.height }
        RectangularShadow { anchors.fill: card; radius: card.radius; blur: 34; offset.y: 10; color: "#90000000"; opacity: card.opacity; scale: card.scale }
        Rectangle {
            id: card
            x: place.x; y: place.y
            width: 292; height: 454; radius: 24
            color: "#fa1f1916"
            scale: root.grown ? 1 : 0.86; opacity: root.grown ? 1 : 0
            Behavior on scale { NumberAnimation { duration: (root.grown ? 300 : 180) * root.pace; easing.type: root.grown ? Easing.OutBack : Easing.InCubic; easing.overshoot: 1.1 } }
            Behavior on opacity { NumberAnimation { duration: 150 * root.pace } }

            Item {
                id: keys
                focus: true
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Escape) { if (Calc.text) Calc.press("C"); else Calc.on = ""; }
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) Calc.press("=");
                    else if (e.key === Qt.Key_Backspace) Calc.press("back");
                    else if (e.key === Qt.Key_Delete) Calc.press("C");
                    else if (e.key === Qt.Key_C && (e.modifiers & Qt.ControlModifier)) screenRow.copy();
                    else if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier) || !Calc.type(e.text)) return;
                    e.accepted = true;
                }
            }
            // The top moves it.
            MouseArea {
                width: parent.width; height: 128
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.ArrowCursor
                drag { target: place; minimumX: 0; minimumY: 0; maximumX: win.width - place.width; maximumY: win.height - place.height; threshold: 4 }
                onPressed: keys.forceActiveFocus()
                onReleased: if (Calc.place.x !== place.x || Calc.place.y !== place.y) { Calc.place = Qt.point(place.x, place.y); Calc.keep(); }
            }
            Rectangle {
                anchors { right: parent.right; top: parent.top; margins: 10 }
                width: 28; height: 28; radius: 9; color: shut.containsMouse ? Theme.active : "transparent"
                Accessible.role: Accessible.Button; Accessible.name: "Close the calculator"
                Icon { anchors.centerIn: parent; name: "x"; size: 15; color: Theme.dim }
                MouseArea { id: shut; anchors.fill: parent; hoverEnabled: true; onClicked: Calc.on = "" }
            }
            Text {
                // The sum before this one. A click brings its result back.
                x: 22; y: 16; width: parent.width - 66; elide: Text.ElideLeft; opacity: 0.75
                text: Calc.tape[0] ? Calc.tape[0].sum + " = " + Calc.tape[0].result : ""
                color: Theme.dim; font { family: Theme.font; pixelSize: 13 }
                MouseArea { anchors.fill: parent; enabled: Calc.tape.length > 0; onClicked: { Calc.text = Calc.tape[0].result.replace(/,/g, ""); Calc.fresh = true; } }
            }
            Item {
                id: screenRow
                x: 22; y: 44; width: parent.width - 44; height: 78
                property bool copied: false
                function copy() { if (Calc.result === "" || !isFinite(Calc.value)) return; Calc.copy(); copied = true; calm.restart(); }
                Timer { id: calm; interval: 1200; onTriggered: screenRow.copied = false }
                Text { anchors { right: parent.right; left: parent.left } horizontalAlignment: Text.AlignRight; elide: Text.ElideLeft; text: Calc.fresh ? "" : Calc.text.replace(/([-+×÷])/g, " $1 "); color: Theme.dim; font { family: Theme.font; pixelSize: 18 } }
                Text {
                    id: big
                    anchors { right: parent.right; left: parent.left; bottom: parent.bottom }
                    horizontalAlignment: Text.AlignRight; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 17
                    text: screenRow.copied ? "Copied" : Calc.wrong ? "Not a sum yet" : Calc.result || (Calc.text ? "" : "0")
                    color: Calc.wrong ? Theme.accent : Theme.cream
                    font { family: Theme.font; pixelSize: 38; weight: Font.Medium; features: ({ "tnum": 1 }) }
                    MouseArea { anchors { right: parent.right; top: parent.top; bottom: parent.bottom } width: Math.min(parent.width, big.contentWidth); cursorShape: Qt.PointingHandCursor; onClicked: { keys.forceActiveFocus(); screenRow.copy(); } }
                }
            }
            Grid {
                x: 18; y: 138; columns: 4; spacing: 8
                Repeater {
                    model: ["C", "()", "%", "÷", "7", "8", "9", "×", "4", "5", "6", "-", "1", "2", "3", "+", "0", ".", "back", "="]
                    Rectangle {
                        id: button
                        required property string modelData
                        readonly property bool sign: "÷×-+".includes(modelData)
                        readonly property bool main: modelData === "="
                        width: 58; height: 52; radius: 15
                        color: main ? (hit.containsMouse ? Qt.lighter(Theme.copper, 1.1) : Theme.copper) : sign ? (hit.containsMouse ? Qt.lighter(Theme.on, 1.15) : Theme.on) : hit.containsMouse ? "#30f7dcc0" : /[\d.]/.test(modelData) ? "#1cf7dcc0" : "#0ef7dcc0"
                        scale: hit.pressed ? 0.93 : 1
                        Behavior on scale { NumberAnimation { duration: 90 } }
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData === "back" ? "Delete the last one" : modelData === "C" ? "Clear" : modelData
                        Icon { visible: button.modelData === "back"; anchors.centerIn: parent; name: "erase"; size: 21; color: Theme.ink }
                        Text { visible: button.modelData !== "back"; anchors.centerIn: parent; text: button.modelData === "-" ? "−" : button.modelData; color: button.main ? "#231710" : button.sign ? Theme.glyph : Theme.ink; font { family: Theme.font; pixelSize: button.sign || button.main ? 24 : 20; weight: Font.Medium } }
                        MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; onPressed: keys.forceActiveFocus(); onClicked: Calc.press(button.modelData) }
                    }
                }
            }
        }
    }
}
