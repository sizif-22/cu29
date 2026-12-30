import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

// The setups, in the middle of the screen. Type a name and press Enter, or click one. The pen opens its editor.
// Escape goes back, then closes. Setups.qml does the work.
Scope {
    id: root
    property var screen
    readonly property bool open: Setups.on !== "" && Setups.on === screen?.name
    readonly property real pace: Island.pace
    property bool alive: false
    property bool grown: false
    property string editing: ""             // the setup being changed
    property int step: -1                   // its open step
    readonly property var setup: Setups.find(editing)
    onOpenChanged: {
        if (open) { leave.stop(); editing = ""; step = -1; input.text = ""; win.at = 0; alive = true; grow.start(); }
        else { grow.stop(); grown = false; leave.restart(); }
    }
    function edit(id) { step = -1; editing = id; keys.forceActiveFocus(); page.contentY = 0; }
    function back() { if (editing) { win.at = Math.max(0, win.found.findIndex(s => s.id === editing)); editing = ""; step = -1; input.forceActiveFocus(); } else Setups.on = ""; }
    Timer { id: grow; interval: 30; onTriggered: { root.grown = true; input.forceActiveFocus(); } }
    Timer { id: leave; interval: 220 * root.pace; onTriggered: root.alive = false }

    PanelWindow {
        id: win
        screen: root.screen
        visible: root.alive
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "cu29-setups"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        mask: Region { item: root.open ? shade : null }

        property int at: 0                  // the selected one
        readonly property var found: Setups.match(input.text)
        onFoundChanged: at = Math.max(0, Math.min(at, found.length - 1))

        Rectangle {
            id: shade
            anchors.fill: parent; color: "#70000000"; opacity: root.grown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 200 * root.pace } }
            MouseArea { anchors.fill: parent; onClicked: Setups.on = "" }
        }
        RectangularShadow { anchors.fill: card; radius: card.radius; blur: 44; offset.y: 14; color: "#a0000000"; opacity: card.opacity; scale: card.scale }
        Rectangle {
            id: card
            readonly property real wants: root.editing ? 76 + form.implicitHeight + 22 : 96 + choices.implicitHeight + 18
            readonly property real most: win.height - 220
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round((win.height - height) / 2)
            width: 620; height: Math.round(Math.min(wants, most)); radius: 24
            color: "#fa1f1916"; clip: true
            opacity: root.grown ? 1 : 0; scale: root.grown ? 1 : 0.92
            Behavior on height { enabled: root.grown; NumberAnimation { duration: 260 * root.pace; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: (root.grown ? 160 : 130) * root.pace } }
            Behavior on scale { NumberAnimation { duration: (root.grown ? 340 : 180) * root.pace; easing.type: root.grown ? Easing.OutBack : Easing.InCubic; easing.overshoot: 0.9 } }
            MouseArea { anchors.fill: parent; onClicked: keys.forceActiveFocus() }
            Item { id: keys; Keys.onEscapePressed: root.back() }

            // ------------------------------------------------- choosing
            Item {
                anchors.fill: parent
                visible: !root.editing
                Icon { x: 30; y: 34; name: "bolt"; size: 24; color: Theme.copper }
                TextInput {
                    id: input
                    x: 70; y: 30; width: parent.width - 100; height: 32
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true; color: Theme.ink; selectionColor: Theme.copper
                    font { family: Theme.font; pixelSize: 21 }
                    onTextEdited: win.at = 0
                    Accessible.name: "Which setup?"
                    Keys.onEscapePressed: if (text) text = ""; else root.back()
                    Keys.onUpPressed: win.at = Math.max(0, win.at - 1)
                    Keys.onDownPressed: win.at = Math.min(win.found.length - 1, win.at + 1)
                    Keys.onTabPressed: if (win.found[win.at]) root.edit(win.found[win.at].id)
                    onAccepted: if (win.found[win.at]) Setups.run(win.found[win.at].id)
                    Text { visible: !input.text; anchors.verticalCenter: parent.verticalCenter; text: "Which setup?"; color: Theme.dim; font: input.font }
                }
                Rectangle { x: 24; y: 82; width: parent.width - 48; height: 1; color: "#18f7dcc0" }
                Flickable {
                    id: rows
                    anchors { fill: parent; topMargin: 92 }
                    contentHeight: choices.implicitHeight + 18; clip: true; interactive: false
                    SmoothWheel { list: rows }
                    Column {
                        id: choices
                        x: 14; width: parent.width - 28; spacing: 2
                        Repeater {
                            model: ScriptModel { values: win.found.map(s => s.id) }
                            Rectangle {
                                id: row
                                required property string modelData
                                required property int index
                                readonly property var its: Setups.find(modelData)
                                readonly property bool on: win.at === index
                                width: choices.width; height: 74; radius: 17
                                color: on ? Theme.active : "transparent"
                                Accessible.role: Accessible.Button
                                Accessible.name: its?.name ?? ""
                                onOnChanged: if (on) rows.contentY = Math.max(0, Math.min(Math.max(0, rows.contentHeight - rows.height), Math.max(y + height - rows.height, Math.min(y, rows.contentY))))
                                MouseArea { anchors.fill: parent; hoverEnabled: true; onPositionChanged: win.at = row.index; onClicked: Setups.run(row.modelData) }
                                Tile { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 46; height: 46; glyph: row.its?.icon ?? "bolt"; tone: row.index }
                                Column {
                                    x: 76; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                    Row {
                                        spacing: 8
                                        Text { width: Math.min(implicitWidth, 380); elide: Text.ElideRight; textFormat: Text.PlainText; text: row.its?.name ?? ""; color: Theme.cream; font { family: Theme.font; pixelSize: 18; weight: Font.DemiBold } }
                                        Icon { visible: Setups.star !== null && Setups.star.id === row.modelData; anchors.verticalCenter: parent.verticalCenter; name: "fav"; size: 14; color: Theme.copper }
                                    }
                                    Row {
                                        spacing: 11
                                        Repeater { model: (row.its?.steps ?? []).slice(0, 12); Icon { required property var modelData; name: Setups.glyph(modelData); size: 16; color: Theme.dim } }
                                        Text { visible: !(row.its?.steps ?? []).length; text: "No steps yet"; color: Theme.dim; font { family: Theme.font; pixelSize: 14 } }
                                    }
                                }
                                Small { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } icon: "pen"; tip: "Change " + (row.its?.name ?? ""); opacity: row.on ? 1 : 0.35; onClicked: root.edit(row.modelData) }
                            }
                        }
                        Text { visible: Setups.broken || (input.text !== "" && !win.found.length); x: 16; height: 44; verticalAlignment: Text.AlignVCenter; textFormat: Text.PlainText
                            text: Setups.broken ? "setups.json has a mistake in it. Nothing was changed." : "No setup matches “" + input.text + "”"; color: Theme.dim; font { family: Theme.font; pixelSize: 15 } }
                        Rectangle {
                            visible: !Setups.broken
                            width: choices.width; height: 52; radius: 17
                            color: more.containsMouse ? Theme.hover : "transparent"
                            Accessible.role: Accessible.Button
                            Accessible.name: "New setup"
                            Icon { x: 28; anchors.verticalCenter: parent.verticalCenter; name: "plus"; size: 18; color: Theme.dim }
                            Text { x: 76; anchors.verticalCenter: parent.verticalCenter; text: "New setup"; color: Theme.dim; font { family: Theme.font; pixelSize: 16 } }
                            MouseArea { id: more; anchors.fill: parent; hoverEnabled: true; onClicked: { root.edit(Setups.add()); title.input.forceActiveFocus(); title.input.selectAll(); } }
                        }
                    }
                }
            }

            // ------------------------------------------------- changing
            Item {
                anchors.fill: parent
                visible: root.setup !== null
                Small { id: home; x: 18; y: 20; icon: "back"; tip: "Back to the setups"; onClicked: root.back() }
                Field {
                    id: title
                    anchors { left: home.right; leftMargin: 8; right: tools.left; rightMargin: 8 }
                    y: 20; hint: "Name of this setup"; input.maximumLength: 40
                    readonly property string saved: root.setup?.name ?? ""
                    onSavedChanged: if (!input.activeFocus || text === "New setup") text = saved
                    function keep() { const t = text.trim(); if (root.setup && t && t !== saved) Setups.change(root.editing, { name: t }); }
                    input.onTextEdited: keep()
                    onAccepted: keys.forceActiveFocus()
                    onCancelled: root.back()
                }
                Connections { target: root; function onEditingChanged() { title.text = root.setup?.name ?? ""; gone.sure = false; } }
                Row {
                    id: tools
                    anchors { right: parent.right; rightMargin: 18 }
                    y: 20
                    Small { icon: "tabs"; tip: "Make a copy"; onClicked: root.edit(Setups.copy(root.editing)) }
                }
                Flickable {
                    id: page
                    anchors { fill: parent; topMargin: 76 }
                    contentHeight: form.implicitHeight + 22; clip: true; interactive: false
                    SmoothWheel { list: page }
                    Column {
                        id: form
                        x: 24; width: parent.width - 48; spacing: 14
                        Row {
                            spacing: 3
                            Repeater {
                                model: Setups.icons
                                Rectangle {
                                    required property string modelData
                                    readonly property bool on: root.setup?.icon === modelData
                                    width: 32; height: 32; radius: 10
                                    color: on ? Theme.on : sign.containsMouse ? Theme.hover : "transparent"
                                    Accessible.role: Accessible.RadioButton
                                    Accessible.name: "Icon " + modelData
                                    Icon { anchors.centerIn: parent; name: parent.modelData; size: 17; color: parent.on ? Theme.glyph : Theme.dim }
                                    MouseArea { id: sign; anchors.fill: parent; hoverEnabled: true; onClicked: Setups.change(root.editing, { icon: parent.modelData }) }
                                }
                            }
                        }
                        Item {
                            width: parent.width; height: 28
                            Icon { x: 8; anchors.verticalCenter: parent.verticalCenter; name: "fav"; size: 18; color: Theme.cream }
                            Text { x: 38; anchors.verticalCenter: parent.verticalCenter; text: "Default setup"; color: Theme.ink; font { family: Theme.font; pixelSize: 15 } }
                            Text { x: 142; anchors.verticalCenter: parent.verticalCenter; text: "opens with Super + Insert"; color: Theme.dim; font { family: Theme.font; pixelSize: 14 } }
                            Toggle { anchors { right: parent.right; verticalCenter: parent.verticalCenter } Accessible.name: "Default setup"; on: Setups.star !== null && Setups.star.id === root.editing; onToggled: Setups.setStar(root.editing, !on) }
                        }
                        Column {
                            width: parent.width; spacing: 6
                            Repeater {
                                // By place, so a field keeps its cursor while it is saved.
                                model: root.setup?.steps.length ?? 0
                                SetupStep { required property int index; width: form.width; at: index; setup: root.editing; its: root.setup?.steps[index] ?? null; open: root.step === index
                                    onPicked: root.step = root.step === index ? -1 : index
                                    onShifted: by => { const s = root.setup.steps, to = index + by; if (to < 0 || to >= s.length) return; keys.forceActiveFocus(); if (root.step >= 0) root.step = -1; Setups.change(root.editing, { steps: Setups.shift(s, index, by) }); }
                                    onDropped: { keys.forceActiveFocus(); root.step = -1; Setups.change(root.editing, { steps: root.setup.steps.filter((x, i) => i !== index) }); }
                                    onFinished: keys.forceActiveFocus() }
                            }
                        }
                        Item {
                            width: parent.width; height: 34
                            Text { anchors.verticalCenter: parent.verticalCenter; text: root.setup?.steps.length ? "Add a step" : "What should it open?"; color: Theme.dim; font { family: Theme.font; pixelSize: 14; weight: Font.Medium } }
                            Row {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                visible: (root.setup?.steps.length ?? 0) > 1; spacing: 11
                                Text { anchors.verticalCenter: parent.verticalCenter; text: "One tab each"; color: Theme.ink; font { family: Theme.font; pixelSize: 14 } }
                                Toggle { Accessible.name: "One tab each"; on: root.setup?.each === true; onToggled: Setups.each(root.editing, !on) }
                            }
                        }
                        Flow {
                            width: parent.width; spacing: 7
                            Repeater {
                                model: Setups.kinds
                                Chip { required property var modelData; glyph: modelData.icon; text: modelData.name; onClicked: { Setups.addStep(root.editing, modelData.kind); root.step = root.setup.steps.length - 1; end.restart(); } }
                            }
                        }
                        Item {
                            width: parent.width; height: 40
                            Choice {
                                id: gone
                                property bool sure: false
                                anchors.verticalCenter: parent.verticalCenter
                                text: sure ? "Remove it?" : "Remove"
                                Accessible.name: sure ? "Press again to remove this setup" : "Remove this setup"
                                onClicked: { if (!sure) { sure = true; calm.restart(); return; } const id = root.editing; root.back(); Setups.remove(id); }
                                Timer { id: calm; interval: 3500; onTriggered: gone.sure = false }
                            }
                            Text { anchors { left: gone.right; leftMargin: 14; verticalCenter: parent.verticalCenter } text: gone.sure ? "Press again to remove this setup" : "Changes are saved as you make them"; color: Theme.dim; font { family: Theme.font; pixelSize: 13 } }
                            Choice { anchors { right: parent.right; verticalCenter: parent.verticalCenter } main: true; text: "Open it"; enabled: (root.setup?.steps.length ?? 0) > 0; onClicked: Setups.run(root.editing) }
                        }
                    }
                    Timer { id: end; interval: 280 * root.pace; onTriggered: page.contentY = Math.max(0, page.contentHeight - page.height) }
                }
            }
        }
    }

    component Small: Rectangle {
        id: small
        property alias icon: sign.name
        property string tip
        property bool hot: false
        signal clicked
        width: 38; height: 40; radius: 12
        color: hot ? Theme.copper : over.containsMouse ? Theme.active : "transparent"
        Accessible.role: Accessible.Button
        Accessible.name: tip
        Icon { id: sign; anchors.centerIn: parent; size: 18; color: small.hot ? "#231710" : Theme.ink }
        MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; onClicked: small.clicked() }
    }
}
