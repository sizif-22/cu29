import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets

// The island: the top bar grows into the message and shrinks back into the bar.
// Click opens the message, right click closes it, the pointer on it keeps it and shows more text.
// Dragged to the left, right or up it flies away.
// While the volume changes it covers the bar and shows only that (Level.qml).
PanelWindow {
    id: win
    property var home                   // the screen it belongs to
    screen: home
    property real barWidth: 300
    property bool barShown: true
    readonly property bool wanted: Island.current !== null && Island.screen === home?.name
    property bool alive: false
    property bool grown: false
    property var view: null             // the message drawn now
    readonly property bool measuring: Level.active && Level.screen === home?.name
    property bool level: false          // the shape of the volume line
    onMeasuringChanged: {
        if (measuring) { leave.stop(); if (!alive) { pill.opacity = 0; alive = true; } rise.start(); }
        else { rise.stop(); level = false; if (!wanted) leave.restart(); }
    }
    Timer { id: rise; interval: 40; onTriggered: { show.start(); win.level = true; } }
    NumberAnimation { id: show; target: pill; property: "opacity"; to: 1; duration: 110 }
    readonly property real pace: Island.pace
    readonly property real full: Math.max(440, barShown ? barWidth + 24 : 0)

    visible: alive
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "cu29-island"
    exclusionMode: ExclusionMode.Ignore
    // As wide as the screen, so a message can fly off to the side. Only the island itself takes clicks.
    anchors { top: true; left: true; right: true }
    implicitHeight: 320
    color: "transparent"
    mask: Region { item: pill }

    onWantedChanged: {
        if (wanted) { leave.stop(); fling.stop(); back.stop(); rig.x = rig.y = 0; view = Island.current; alive = true; grow.start(); }
        else if (thrown) { thrown = false; grow.stop(); if (!measuring) pill.opacity = 0; grown = false; rig.x = rig.y = 0; if (!measuring) leave.restart(); }
        else { grow.stop(); grown = false; if (!measuring) leave.restart(); }
    }
    // The window needs a moment to appear before it can move.
    Timer { id: grow; interval: 40; onTriggered: { pill.opacity = 1; win.grown = true; } }
    SequentialAnimation {
        id: leave
        PauseAnimation { duration: 330 * win.pace }
        NumberAnimation { target: pill; property: "opacity"; to: 0; duration: 130 * win.pace }
        ScriptAction { script: { win.alive = false; win.view = null; Island.held = false; } }
    }
    Connections {
        target: Island
        function onCurrentChanged() {
            if (!win.wanted || !win.view) return;
            if (Island.current.key === win.view.key) win.view = Island.current;
            else if (win.thrown) { win.thrown = false; win.view = Island.current; rig.x = 0; rig.y = -110; back.start(); }     // the next one drops in
            else swap.restart();
        }
    }
    // The next message slides in where the last one was.
    SequentialAnimation {
        id: swap
        ParallelAnimation {
            NumberAnimation { target: content; property: "fade"; to: 0; duration: 130 * win.pace; easing.type: Easing.InQuad }
            NumberAnimation { target: content; property: "shift"; to: -12; duration: 130 * win.pace; easing.type: Easing.InQuad }
        }
        ScriptAction { script: { if (Island.current) win.view = Island.current; content.shift = 14; } }
        ParallelAnimation {
            NumberAnimation { target: content; property: "fade"; to: 1; duration: 220 * win.pace }
            NumberAnimation { target: content; property: "shift"; to: 0; duration: 380 * win.pace; easing.type: Easing.OutBack }
        }
    }

    // Dragging. Thrown far or fast enough it leaves; else it springs back.
    property bool thrown: false
    function release(vx, vy) {
        const side = Math.abs(rig.x) > 110 || (Math.abs(vx) > 0.7 && Math.abs(rig.x) > 24);
        const up = rig.y < -30 || (vy < -0.6 && rig.y < -10);
        if (!side && !up) { back.start(); return; }
        const across = side && Math.abs(rig.x) >= Math.abs(rig.y);
        flyX.to = across ? Math.sign(rig.x) * (width + full) / 2 : rig.x;
        flyY.to = across ? rig.y : -140;
        fling.start();
    }
    ParallelAnimation {
        id: back
        NumberAnimation { target: rig; property: "x"; to: 0; duration: 420 * win.pace; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
        NumberAnimation { target: rig; property: "y"; to: 0; duration: 420 * win.pace; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
    }
    SequentialAnimation {
        id: fling
        ParallelAnimation {
            NumberAnimation { id: flyX; target: rig; property: "x"; duration: 230 * win.pace; easing.type: Easing.OutQuad }
            NumberAnimation { id: flyY; target: rig; property: "y"; duration: 230 * win.pace; easing.type: Easing.OutQuad }
        }
        ScriptAction { script: { win.thrown = true; if (win.view && Island.queue.some(m => m.key === win.view.key)) Island.close(win.view); else { win.thrown = false; back.start(); } } }
    }

    Item {
    id: rig
    width: parent.width; height: parent.height
    opacity: 1 - Math.min(0.75, Math.max(Math.abs(x) / 420, -y / 120))

    RectangularShadow {
        anchors.fill: pill
        radius: pill.radius
        offset.y: 8
        blur: 28
        color: "#90000000"
        opacity: pill.opacity * content.arrive
    }

    Rectangle {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        // Behind a maximized window there is no bar: then it drops in from the edge.
        y: win.grown || win.level || win.barShown ? 8 : -44
        width: win.level ? Math.max(340, win.barShown ? win.barWidth : 0) : win.grown ? win.full : win.barShown ? win.barWidth : 160
        height: win.level ? 40 : win.grown ? content.height : 34
        radius: win.level ? 20 : win.grown ? 28 : 12
        // Lit from above.
        gradient: Gradient {
            GradientStop { position: 0; color: "#2c231e" }
            GradientStop { position: 1; color: "#1c1613" }
        }
        opacity: 0
        clip: true
        component Move: NumberAnimation {
            duration: (win.grown ? 520 : 360) * win.pace
            easing.type: win.grown ? Easing.OutBack : Easing.OutQuint
            easing.overshoot: 1.25
        }
        Behavior on width { enabled: win.alive; Move {} }
        Behavior on height { enabled: win.alive; Move { duration: (win.grown ? 600 : 330) * win.pace } }
        Behavior on radius { enabled: win.alive; Move { easing.type: Easing.OutCubic } }
        Behavior on y { enabled: win.alive; Move {} }

        HoverHandler { id: over; onHoveredChanged: hand.hold() }
        MouseArea {
            id: hand
            property point from
            property point last
            property real when: 0
            property real vx: 0
            property real vy: 0
            property bool dragged: false
            function hold() { Island.held = over.hovered || (pressed && win.wanted); }
            anchors.fill: parent
            enabled: win.wanted && !fling.running && !win.level
            preventStealing: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: pressed && dragged ? Qt.ClosedHandCursor : Qt.ArrowCursor
            onPressedChanged: hold()
            onPressed: e => { back.stop(); dragged = false; vx = vy = 0; from = last = mapToItem(null, e.x, e.y); when = Date.now(); }
            onPositionChanged: e => {
                if (!(pressedButtons & Qt.LeftButton)) return;
                const p = mapToItem(null, e.x, e.y), x = p.x - from.x, y = p.y - from.y, t = Date.now();
                if (!dragged && Math.hypot(x, y) < 7) return;
                dragged = true;
                if (t > when) { vx = 0.6 * vx + 0.4 * (p.x - last.x) / (t - when); vy = 0.6 * vy + 0.4 * (p.y - last.y) / (t - when); last = p; when = t; }
                rig.x = x;
                rig.y = y < 0 ? y : y * 0.12;       // down only gives a little
            }
            onReleased: if (dragged) win.release(Date.now() - when > 90 ? 0 : vx, Date.now() - when > 90 ? 0 : vy)
            onCanceled: back.start()
            onClicked: e => { if (dragged) return; const m = Island.current; if (m) e.button === Qt.RightButton ? Island.close(m) : Island.open(m); }
        }

        // The volume, the microphone or the brightness: an icon, a line that moves, a number.
        Item {
            id: line
            anchors.fill: parent
            opacity: win.level ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 170 * win.pace; easing.type: Easing.OutCubic } }
            readonly property bool mic: Level.kind === "mic"
            readonly property bool keys: Level.kind === "keys"
            Item {
                id: sign
                x: 15; anchors.verticalCenter: parent.verticalCenter
                width: 20; height: 20
                Icon { anchors.centerIn: parent; size: 20; name: line.keys ? "keys" : Level.kind === "light" ? "sun" : line.mic ? (Level.off ? "micOff" : "mic") : Level.off ? "mute" : "sound"; color: Level.off ? Theme.accent : Theme.cream }
                SequentialAnimation {
                    id: pop
                    NumberAnimation { target: sign; property: "scale"; to: 1.22; duration: 70; easing.type: Easing.OutQuad }
                    NumberAnimation { target: sign; property: "scale"; to: 1; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2.5 }
                }
                Connections { target: Level; function onNudge() { pop.restart(); } }
            }
            Rectangle {
                id: groove
                visible: !line.keys
                anchors { left: sign.right; leftMargin: 14; right: parent.right; rightMargin: Level.off || line.mic ? 88 : 62; verticalCenter: parent.verticalCenter }
                height: 6; radius: 3
                color: "#24f7dcc0"
                Rectangle {
                    height: parent.height; radius: 3
                    width: Level.off || Level.value <= 0 ? 0 : Math.max(6, parent.width * Level.value / Level.most)
                    Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#b05c2a" } GradientStop { position: 1; color: "#f0a468" } }
                }
            }
            Text {
                id: amount
                visible: !line.keys
                anchors { right: parent.right; rightMargin: 17; verticalCenter: parent.verticalCenter }
                text: line.mic ? (Level.off ? "Mic off" : "Mic on") : Level.off ? "Muted" : Math.round(Level.value * 100)
                color: Theme.cream
                font { family: Theme.font; pixelSize: 15; weight: Font.Medium; features: ({ "tnum": 1 }) }
            }
            Text {
                visible: line.keys
                anchors.centerIn: parent
                text: Niri.arabic ? "العربية" : "English"
                color: Theme.cream
                font { family: Theme.font; pixelSize: 16; weight: Font.Medium }
            }
            WheelHandler { onWheel: e => { if (win.level && e.angleDelta.y) Level.turn(e.angleDelta.y > 0 ? 0.05 : -0.05); } }
        }

        Item {
            id: content
            property real fade: 1
            property real shift: 0
            readonly property var buttons: win.view?.buttons ?? []
            readonly property bool wide: over.hovered && buttons.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: shift
            width: win.full
            height: head.height + (wide ? 50 : 0)
            opacity: fade * arrive * (1 - line.opacity)
            visible: opacity > 0
            scale: 0.86 + 0.14 * arrive
            transformOrigin: Item.Top
            property real arrive: win.grown ? 1 : 0
            Behavior on arrive {
                SequentialAnimation {
                    PauseAnimation { duration: win.grown ? 110 * win.pace : 0 }
                    NumberAnimation { duration: (win.grown ? 260 : 120) * win.pace; easing.type: Easing.OutCubic }
                }
            }

            Item {
                id: head
                width: parent.width
                height: Math.max(80, words.height + 32)

                // Who it is from: a person's initials, an app's icon, a picture or a sign.
                Item {
                    id: mark
                    x: 16
                    anchors.verticalCenter: parent.verticalCenter
                    width: picture.ready && picture.wide ? 78 : 48; height: 48
                    scale: win.grown ? 1 : 0.4
                    Behavior on scale { SequentialAnimation { PauseAnimation { duration: win.grown ? 130 * win.pace : 0 } NumberAnimation { duration: 460 * win.pace; easing.type: Easing.OutBack; easing.overshoot: 2.4 } } }
                    Rectangle {
                        visible: !picture.ready
                        anchors.fill: parent
                        radius: win.view?.initials ? 24 : 15
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.lighter(win.view?.tint ?? Theme.on, 1.3) }
                            GradientStop { position: 1; color: win.view?.tint ?? Theme.on }
                        }
                        Text { visible: text !== ""; anchors.centerIn: parent; text: win.view?.initials ?? ""; textFormat: Text.PlainText; color: Theme.glyph; font { family: Theme.font; pixelSize: 18; weight: Font.DemiBold } }
                        Icon { visible: !win.view?.initials; anchors.centerIn: parent; name: win.view?.glyph || "bell"; size: 26; color: Theme.glyph }
                    }
                    // On a person: what they sent.
                    Rectangle {
                        visible: (win.view?.initials ?? "") !== "" && !picture.ready
                        x: 31; y: 31; width: 22; height: 22; radius: 11
                        color: "#241c18"
                        Rectangle { anchors.centerIn: parent; width: 18; height: 18; radius: 9; color: Theme.copper }
                        Icon { anchors.centerIn: parent; name: win.view?.glyph || "bell"; size: 12; stroke: 2.2; color: "#241c18" }
                    }
                    ClippingRectangle {
                        anchors.fill: parent
                        visible: picture.ready
                        radius: 12
                        color: "transparent"
                        Image {
                            id: picture
                            readonly property bool wide: sourceSize.width > sourceSize.height * 1.3
                            anchors.fill: parent
                            readonly property bool ready: status === Image.Ready
                            sourceSize.height: 144
                            fillMode: win.view?.cover ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                            asynchronous: true
                            source: win.view?.image ?? ""
                        }
                    }
                }

                Column {
                    id: words
                    anchors { left: mark.right; leftMargin: 15; right: clock.visible ? clock.left : parent.right; rightMargin: clock.visible ? 14 : 22; verticalCenter: parent.verticalCenter }
                    spacing: 3
                    Item {
                        width: parent.width; height: title.height
                        Text { id: title; anchors { left: parent.left; right: note.left; rightMargin: 12 } elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft; textFormat: Text.PlainText; text: win.view?.title ?? ""; color: Theme.cream; font { family: Theme.font; pixelSize: 17; weight: Font.DemiBold } }
                        Text { id: note; anchors { right: parent.right; baseline: title.baseline } textFormat: Text.PlainText; text: Island.queue.length > 1 ? Island.queue.length - 1 + " more" : win.view?.note ?? ""; color: Theme.dim; font { family: Theme.font; pixelSize: 13 } }
                    }
                    Text { visible: text !== ""; width: parent.width; wrapMode: Text.Wrap; maximumLineCount: over.hovered ? 8 : 2; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft; textFormat: Text.PlainText; text: win.view?.body ?? ""; color: Theme.ink; opacity: 0.86; lineHeight: 1.08; font { family: Theme.font; pixelSize: 15 } }
                }

                // A number that matters: minutes to a prayer, the battery.
                Row {
                    id: clock
                    visible: (win.view?.minutes ?? "") !== ""
                    anchors { right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter }
                    spacing: 5
                    Text { id: big; text: win.view?.minutes ?? ""; color: Theme.copper; font { family: Theme.font; pixelSize: 34; weight: Font.Light; features: ({ "tnum": 1 }) } }
                    Text { anchors.baseline: big.baseline; text: win.view?.unit ?? "min"; color: Theme.dim; font { family: Theme.font; pixelSize: 14 } }
                }
            }

            // The pointer on it brings the buttons.
            Row {
                anchors { left: parent.left; leftMargin: 79; top: head.bottom; topMargin: -2 }
                spacing: 8
                opacity: content.wide ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 180 * win.pace } }
                Repeater {
                    model: content.buttons
                    Rectangle {
                        id: button
                        required property var modelData
                        required property int index
                        width: label.implicitWidth + 28; height: 34; radius: 11
                        color: index === 0 ? (touch.containsMouse ? Qt.lighter(Theme.copper, 1.1) : Theme.copper) : touch.containsMouse ? "#38f7dcc0" : Theme.active
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.text
                        Text { id: label; anchors.centerIn: parent; text: button.modelData.text; textFormat: Text.PlainText; color: button.index === 0 ? "#231710" : Theme.ink; font { family: Theme.font; pixelSize: 14; weight: Font.Medium } }
                        MouseArea { id: touch; anchors.fill: parent; hoverEnabled: true; onClicked: { const m = Island.current; if (!m) return; Island.drop(m.key); button.modelData.run(); } }
                    }
                }
            }
        }
    }
    }
}
