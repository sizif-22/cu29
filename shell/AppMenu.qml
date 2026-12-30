import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

// The right-click menu of an app, in the dock and in the app menu. What the app itself offers comes from Extras.
// Escape or a click outside closes it.
PanelWindow {
    id: root
    readonly property bool open: Apps.menu !== null
    property var at: null           // stays while it fades out
    readonly property string app: at?.id ?? ""
    readonly property var wins: app ? Apps.wins(app) : []
    readonly property bool pinned: Apps.pins.includes(app)
    readonly property var together: app ? Apps.together(app) : []
    property bool sure: false
    property bool shown: false
    readonly property var sections: app ? Extras.sections(app) : []
    // Its own things take a moment to find: wait for them, but not long.
    readonly property bool ready: Extras.ready
    onReadyChanged: if (ready && open && !shown) { grow.stop(); reveal(); }
    function reveal() { shown = true; keys.forceActiveFocus(); }
    onOpenChanged: { if (open) { at = Apps.menu; sure = false; leave.stop(); Extras.ask(at.id); grow.restart(); } else { grow.stop(); shown = false; leave.restart(); } }
    Connections { target: Apps; function onMenuChanged() { if (Apps.menu && root.at !== Apps.menu) { const other = root.at?.id !== Apps.menu.id; root.at = Apps.menu; root.sure = false; if (other && root.shown) Extras.ask(root.app); } } }
    Timer { id: grow; interval: 220; onTriggered: root.reveal() }
    Timer { id: beat; interval: 450 }       // a double click is not a yes
    Timer { id: leave; interval: 150; onTriggered: root.at = null }
    function done(f) { const id = app; Apps.menu = null; f(id); }

    visible: open || leave.running
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "cu29-appmenu"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    mask: Region { width: root.open ? root.width : 0; height: root.open ? root.height : 0 }
    Item { id: keys; focus: true; Keys.onEscapePressed: Apps.menu = null }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onPressed: Apps.menu = null }

    RectangularShadow { anchors.fill: card; radius: card.radius; offset.y: 8; blur: 28; color: "#90000000"; opacity: card.opacity; scale: card.scale; transformOrigin: Item.Bottom }
    Rectangle {
        id: card
        x: Math.round(Math.max(12, Math.min(root.width - width - 12, (root.at?.x ?? 0) - width / 2)))
        y: Math.round(Math.max(12, (root.at?.y ?? 0) - height))
        width: root.sections.length ? 312 : 262; height: list.implicitHeight + 14
        radius: 18
        color: "#f7241d19"
        opacity: root.shown ? 1 : 0
        scale: root.shown ? 1 : 0.9
        transformOrigin: Item.Bottom
        Behavior on opacity { NumberAnimation { duration: 130 } }
        Behavior on scale { NumberAnimation { duration: root.shown ? 240 : 130; easing.type: root.shown ? Easing.OutBack : Easing.InQuad; easing.overshoot: 1.3 } }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }
        Column {
            id: list
            x: 7; y: 7; width: parent.width - 14
            Text { width: parent.width; height: 34; leftPadding: 11; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; textFormat: Text.PlainText; text: root.at?.name ?? (root.app ? Apps.info(root.app).name : ""); color: Theme.dim; font { family: Theme.font; pixelSize: 14; weight: Font.Medium } }
            // What the app itself offers.
            Repeater {
                model: root.sections
                Column {
                    id: part
                    required property var modelData
                    required property int index
                    width: list.width
                    Text { visible: part.modelData.title !== ""; width: parent.width; height: 28; leftPadding: 11; verticalAlignment: Text.AlignVCenter; text: part.modelData.title; color: Theme.copper; font { family: Theme.font; pixelSize: 13; weight: Font.Medium } }
                    Item { visible: part.modelData.title === "" && part.index > 0; width: 1; height: 4 }
                    Repeater {
                        model: part.modelData.lines
                        AppMenuLine {
                            required property var modelData
                            icon: modelData.icon; text: modelData.text; note: modelData.note ?? ""; count: String(modelData.count ?? "")
                            opacity: modelData.quiet ? 0.6 : 1
                            pinnable: modelData.pin !== undefined; pinned: modelData.pinned ?? false
                            onPin: Extras.pin(root.app, modelData.pin)
                            onClicked: { const l = modelData; root.done(() => { Apps.open = false; Extras.go(l); }); }
                        }
                    }
                }
            }
            AppMenuLine { visible: root.app !== "" && Quiet.off(root.app); icon: "bell"; text: "Resume notifications"; note: Quiet.note(root.app); onClicked: root.done(id => Quiet.resume(id)) }
            AppMenuChips { visible: root.app !== "" && Quiet.talks(root.app) && !Quiet.off(root.app); icon: "bellOff"; text: "Pause"; choices: [{ text: "30 min", value: 30 }, { text: "1 h", value: 60 }, { text: "Stay off", value: 0 }]; onPicked: v => root.done(id => Quiet.pause(id, v)) }
            Rectangle { visible: root.sections.length > 0 || (root.app !== "" && Quiet.talks(root.app)); x: 11; width: parent.width - 22; height: 13; color: "transparent"; Rectangle { y: 6; width: parent.width; height: 1; color: "#1cf7dcc0" } }
            // Its windows, when there is more than one.
            Repeater {
                model: root.wins.length > 1 ? root.wins.slice(0, 8) : []
                AppMenuLine { required property var modelData; icon: "window"; text: modelData.title || Apps.info(root.app).name; onClicked: { const w = modelData; root.done(() => { Apps.open = false; Niri.show(w); }); } }
            }
            AppMenuLine { icon: root.wins.length ? "plus" : "forward"; text: root.wins.length ? "Open again" : "Open"; onClicked: root.done(id => { Apps.open = false; Apps.start(id); }) }
            AppMenuLine { icon: root.pinned ? "unpin" : "pin2"; text: root.pinned ? "Unpin from the dock" : "Pin to the dock"; onClicked: root.done(id => root.pinned ? Apps.unpin(id) : Apps.pin(id)) }
            AppMenuLine { visible: root.wins.length > 0; icon: "x"; text: root.wins.length > 1 ? "Close " + (root.wins.length > 2 ? "all " + root.wins.length : "both") + " windows" : "Close"; onClicked: root.done(id => Apps.close(id)) }
            // Loses what is not saved, so it takes a second click.
            Text { visible: root.sure; width: parent.width; wrapMode: Text.Wrap; leftPadding: 11; rightPadding: 11; topPadding: 8; bottomPadding: 6; textFormat: Text.PlainText; text: "Unsaved work is lost." + (root.together.length ? " Also ends " + root.together.join(" and ") + "." : ""); color: "#e8b08c"; font { family: Theme.font; pixelSize: 13 } }
            AppMenuLine { visible: root.wins.length > 0; icon: "stop"; hot: root.sure; text: root.sure ? "Click again to end it" : "End task"; onClicked: { if (!root.sure) { root.sure = true; beat.restart(); } else if (!beat.running) root.done(id => Apps.end(id)); } }
        }
    }
}
