import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

// A panel that grows out of a button in the top bar and shrinks back into it.
// Escape or a click outside closes it.
Scope {
    id: root
    property var screen
    property bool open: false
    property bool behind: true              // a click outside closes it
    property real panelWidth: 400
    property real panelHeight: 400
    property real centerX: (screen?.width ?? 1920) / 2      // where it ends up
    property real fromX: centerX                            // the button it comes from
    readonly property real pace: Island.pace
    default property alias content: holder.data
    signal dismissed

    readonly property real left: Math.round(Math.max(12, Math.min((screen?.width ?? 1920) - panelWidth - 12, centerX - panelWidth / 2)))
    readonly property int around: 60        // room for the shadow and the bounce
    property bool alive: false
    property bool grown: false
    property bool settled: false            // done moving: now the glass comes

    onOpenChanged: {
        if (open) { leave.stop(); alive = true; grow.start(); }
        else { grow.stop(); settle.stop(); settled = false; grown = false; leave.restart(); }
    }
    onPanelHeightChanged: if (grown) { settled = false; settle.restart(); }
    // The window needs a moment to appear before it can move.
    Timer { id: grow; interval: 30; onTriggered: { root.grown = true; settle.restart(); } }
    Timer { id: settle; interval: 440 * root.pace; onTriggered: root.settled = true }
    Timer { id: leave; interval: 270 * root.pace; onTriggered: root.alive = false }

    PanelWindow {
        screen: root.screen
        visible: root.open && root.behind
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "cu29-outside"
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        MouseArea { anchors.fill: parent; onClicked: root.dismissed() }
    }
    // Only the blur. niri blurs a window as one whole rectangle, so it waits until the shape is there.
    PanelWindow {
        screen: root.screen
        visible: root.settled
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "cu29-menu"
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; left: true }
        margins { top: 50; left: root.left }
        implicitWidth: root.panelWidth
        implicitHeight: root.panelHeight
        color: "#01000000"
        mask: Region {}
    }
    PanelWindow {
        screen: root.screen
        visible: root.alive
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "cu29-sheet"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; left: true }
        margins { left: root.left - root.around }
        implicitWidth: root.panelWidth + root.around * 2
        implicitHeight: Math.min(root.screen?.height ?? 1080, 960)
        color: "transparent"
        mask: Region { item: sheet }

        RectangularShadow {
            anchors.fill: sheet
            radius: sheet.radius
            offset.y: 10
            blur: 34
            color: "#80000000"
            opacity: root.settled ? 0 : sheet.opacity
            Behavior on opacity { NumberAnimation { duration: 200 * root.pace } }
        }
        Rectangle {
            id: sheet
            readonly property real startX: root.fromX - root.left + root.around - 60
            x: root.grown ? root.around : startX
            y: root.grown ? 50 : 40
            width: root.grown ? root.panelWidth : 120
            height: root.grown ? root.panelHeight : 26
            radius: root.grown ? 24 : 12
            opacity: root.grown ? 1 : 0
            color: root.settled ? "#d91b1613" : "#fa1b1613"
            clip: true
            component Move: NumberAnimation {
                duration: (root.grown ? 430 : 260) * root.pace
                easing.type: root.grown ? Easing.OutBack : Easing.OutCubic
                easing.overshoot: 0.7
            }
            Behavior on x { enabled: root.alive; Move {} }
            Behavior on y { enabled: root.alive; Move {} }
            Behavior on width { enabled: root.alive; Move {} }
            Behavior on height { enabled: root.alive; Move {} }
            Behavior on radius { enabled: root.alive; Move { easing.type: Easing.OutCubic } }
            Behavior on opacity { enabled: root.alive; NumberAnimation { duration: (root.grown ? 110 : 240) * root.pace; easing.type: root.grown ? Easing.OutQuad : Easing.InQuad } }
            Behavior on color { ColorAnimation { duration: 220 * root.pace } }

            Item {
                id: holder
                anchors.horizontalCenter: parent.horizontalCenter
                width: root.panelWidth; height: root.panelHeight
                y: root.grown ? 0 : -14
                opacity: root.grown ? 1 : 0
                scale: root.grown ? 1 : 0.94
                transformOrigin: Item.Top
                Behavior on y { NumberAnimation { duration: 420 * root.pace; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 420 * root.pace; easing.type: Easing.OutCubic } }
                Behavior on opacity {
                    SequentialAnimation {
                        PauseAnimation { duration: root.grown ? 90 * root.pace : 0 }
                        NumberAnimation { duration: (root.grown ? 260 : 130) * root.pace }
                    }
                }
            }
        }
    }
}
