// The lock screen. A program of its own, started by lock/cu29-lock:
// if it ever fails, that script starts swaylock and the screen stays locked.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Services.UPower

ShellRoot {
    id: root
    property string typed: ""
    property string person: Quickshell.env("USER")
    property string picture: ""
    property string problem: ""
    property bool capsLock: false
    property bool visiblePassword: false
    property bool leaving: false
    readonly property bool checking: pam.active
    signal refused

    function check() {
        if (!typed || checking || leaving) return;
        problem = "";
        visiblePassword = false;
        if (!pam.start()) refuse("Could not check the password. Try again.");
    }
    function refuse(why) {
        typed = "";
        problem = why;
        refused();
    }

    PamContext {
        id: pam
        configDirectory: "/etc/pam.d"
        config: "swaylock"
        onResponseRequiredChanged: if (responseRequired) respond(root.typed)
        onCompleted: result => {
            if (result === PamResult.Success) { root.typed = ""; root.leaving = true; leave.start(); }
            else root.refuse(result === PamResult.Failed ? "Wrong password. Try again." : "Could not check the password. Try again.");
        }
        onError: root.refuse("Could not check the password. Try again.")
    }

    // Fade out, let go of the screen, then stop. 42 tells cu29-lock that this was a real unlock.
    Timer { id: leave; interval: 220; onTriggered: { lock.locked = false; stop2.start(); } }
    Timer { id: stop2; interval: 120; onTriggered: Qt.exit(42) }

    // Nothing half-typed stays behind.
    Timer { running: root.typed !== "" && !root.checking; interval: 30000; onTriggered: root.typed = "" }
    onTypedChanged: if (typed) problem = ""

    WlSessionLock {
        id: lock
        locked: true
        onSecureStateChanged: if (secure) Quickshell.execDetached(["touch", Quickshell.env("CU29_LOCK_READY") || "/dev/null"])

        WlSessionLockSurface {
            id: surface
            color: Theme.ground

            Image { anchors.fill: parent; fillMode: Image.PreserveAspectCrop; source: Qt.resolvedUrl("wallpaper/astronaut.png") }
            // Quiet behind the text, untouched around the astronaut.
            Rectangle {
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                width: parent.width * 0.42
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#b30b0908" }
                    GradientStop { position: 0.55; color: "#800b0908" }
                    GradientStop { position: 1; color: "#000b0908" }
                }
            }

            Column {
                id: content
                readonly property var locale: Qt.locale("en_US")
                x: Math.round(parent.width * 0.0625)
                anchors.verticalCenter: parent.verticalCenter
                width: 400
                opacity: 0
                Component.onCompleted: opacity = Qt.binding(() => root.leaving ? 0 : 1)
                Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                Dots { text: Qt.formatDateTime(clock.date, "HH:mm"); pitch: 16 }
                Item { width: 1; height: 34 }
                Text {
                    text: content.locale.toString(clock.date, "dddd, d MMMM")
                    color: Theme.ink
                    font { family: Theme.font; pixelSize: 25; weight: Font.Medium }
                }
                Text {
                    readonly property var battery: UPower.displayDevice
                    visible: battery?.isLaptopBattery ?? false
                    topPadding: 4
                    text: (battery?.state === UPowerDeviceState.Charging ? "Charging, " : "Battery ") + Math.round((battery?.percentage ?? 0) * 100) + "%"
                    color: battery && battery.percentage < 0.15 && battery.state !== UPowerDeviceState.Charging ? Theme.accent : Theme.dim
                    font { family: Theme.font; pixelSize: 17 }
                }

                Item { width: 1; height: 120 }

                Row {
                    spacing: 14
                    Item {
                        width: 48; height: 48
                        Rectangle {
                            anchors.fill: parent; radius: 24; color: Theme.on
                            Text { visible: face.status !== Image.Ready; anchors.centerIn: parent; text: root.person[0].toUpperCase(); color: Theme.glyph; font { family: Theme.font; pixelSize: 21; weight: Font.Medium } }
                        }
                        Image {
                            id: face
                            anchors.fill: parent
                            source: root.picture
                            sourceSize: Qt.size(96, 96)
                            fillMode: Image.PreserveAspectCrop
                            layer.enabled: true
                            layer.effect: MultiEffect { maskEnabled: true; maskSource: circle; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                        }
                        Rectangle { id: circle; anchors.fill: parent; radius: 24; visible: false; layer.enabled: true }
                    }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: root.person; color: Theme.ink; font { family: Theme.font; pixelSize: 20; weight: Font.Medium } }
                }

                Item { width: 1; height: 18 }

                // ------------------------------------------ password field
                Rectangle {
                    id: field
                    width: parent.width; height: 60; radius: 18
                    color: "#e6241d19"
                    transform: Translate { id: nudge }
                    SequentialAnimation {
                        id: shake
                        NumberAnimation { target: nudge; property: "x"; to: -9; duration: 55 }
                        NumberAnimation { target: nudge; property: "x"; to: 8; duration: 75 }
                        NumberAnimation { target: nudge; property: "x"; to: -5; duration: 70 }
                        NumberAnimation { target: nudge; property: "x"; to: 0; duration: 80 }
                    }
                    Connections { target: root; function onRefused() { shake.restart(); } }

                    TextInput {
                        id: input
                        anchors { left: parent.left; leftMargin: 22; right: eye.left; rightMargin: 8; top: parent.top; bottom: parent.bottom }
                        verticalAlignment: TextInput.AlignVCenter
                        focus: true
                        readOnly: root.checking || root.leaving
                        echoMode: root.visiblePassword ? TextInput.Normal : TextInput.NoEcho
                        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                        maximumLength: 512
                        clip: true
                        color: Theme.cream
                        selectionColor: Theme.copper
                        cursorDelegate: Item {}
                        font { family: Theme.font; pixelSize: 19 }
                        text: root.typed
                        onTextEdited: root.typed = text
                        onAccepted: root.check()
                        Component.onCompleted: forceActiveFocus()
                        Keys.onPressed: e => { caps.reload(); e.accepted = false; }
                        Keys.onReleased: e => { caps.reload(); e.accepted = false; }
                        Keys.onEscapePressed: { root.typed = ""; root.problem = ""; }
                        Connections { target: root; function onTypedChanged() { if (input.text !== root.typed) input.text = root.typed; } }
                    }
                    Text {
                        visible: !root.typed && !root.checking
                        anchors { left: input.left; verticalCenter: parent.verticalCenter }
                        text: "Password"
                        color: Theme.dim
                        font { family: Theme.font; pixelSize: 19 }
                    }
                    // One dot for each character, like the clock. They ripple while the password is checked.
                    Row {
                        id: beads
                        visible: !root.visiblePassword
                        anchors { left: input.left; verticalCenter: parent.verticalCenter }
                        readonly property int most: 17
                        spacing: 5
                        Repeater {
                            model: Math.min(beads.most, root.typed.length)
                            Rectangle {
                                id: bead
                                required property int index
                                width: 11; height: 11; radius: 5.5
                                color: Theme.copper
                                scale: 0
                                Component.onCompleted: scale = 1
                                Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutBack } }
                                SequentialAnimation on y {
                                    running: root.checking
                                    loops: Animation.Infinite
                                    onRunningChanged: if (!running) bead.y = 0
                                    PauseAnimation { duration: bead.index * 45 }
                                    NumberAnimation { to: -5; duration: 170; easing.type: Easing.OutQuad }
                                    NumberAnimation { to: 0; duration: 170; easing.type: Easing.InQuad }
                                    PauseAnimation { duration: 420 + (beads.most - bead.index) * 45 }
                                }
                            }
                        }
                    }
                    Rectangle {
                        id: eye
                        anchors { right: go.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
                        width: 40; height: 40; radius: 12
                        opacity: root.typed && !root.checking ? 1 : 0
                        color: look.containsMouse ? Theme.hover : "transparent"
                        Accessible.role: Accessible.Button
                        Accessible.name: root.visiblePassword ? "Hide password" : "Show password"
                        Icon { anchors.centerIn: parent; name: root.visiblePassword ? "eyeOff" : "eye"; size: 21; color: Theme.dim }
                        MouseArea { id: look; anchors.fill: parent; hoverEnabled: true; enabled: eye.opacity > 0; onClicked: root.visiblePassword = !root.visiblePassword }
                    }
                    Rectangle {
                        id: go
                        anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
                        width: 42; height: 42; radius: 13
                        color: root.typed ? (enter.containsMouse ? "#ea8f54" : Theme.copper) : Theme.active
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Accessible.role: Accessible.Button
                        Accessible.name: "Unlock"
                        Icon { anchors.centerIn: parent; name: "forward"; size: 22; stroke: 2.1; color: root.typed ? "#1b1613" : Theme.dim }
                        MouseArea { id: enter; anchors.fill: parent; hoverEnabled: true; onClicked: root.check() }
                    }
                }

                Text {
                    topPadding: 13
                    leftPadding: 22
                    text: root.checking ? "Checking" : root.problem || (root.capsLock ? "Caps Lock is on" : " ")
                    color: root.problem ? "#f0a27a" : root.capsLock && !root.checking ? Theme.accent : Theme.dim
                    font { family: Theme.font; pixelSize: 16 }
                }
            }
        }
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }
    FileView { id: caps; onLoaded: root.capsLock = text().trim() !== "0" }
    Process {
        running: true
        command: ["sh", "-c", 'getent passwd "$USER" | cut -d: -f5 | cut -d, -f1 | sed "s/^/name /"; for f in ~/.face "/var/lib/AccountsService/icons/$USER"; do [ -r "$f" ] && echo "face $f" && break; done; for c in /sys/class/leds/*::capslock/brightness; do [ -r "$c" ] && echo "caps $c" && break; done']
        stdout: SplitParser {
            onRead: line => {
                const kind = line.split(" ", 1)[0], rest = line.slice(kind.length + 1);
                if (kind === "name" && rest) root.person = rest;
                if (kind === "face") root.picture = "file://" + rest;
                if (kind === "caps") caps.path = rest;
            }
        }
    }
}
