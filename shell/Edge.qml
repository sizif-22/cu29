import QtQuick
import Quickshell
import Quickshell.Wayland

// A one pixel strip at the screen edge. While a window fills the screen, touching the
// strip brings the bar or the dock back until the pointer leaves it.
PanelWindow {
    id: root
    property bool active: false
    property bool inside: false     // the pointer is on the bar or dock itself
    property bool peek: false
    visible: active
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "cu29-edge"
    exclusionMode: ExclusionMode.Ignore
    implicitHeight: 1
    color: "transparent"
    onActiveChanged: peek = false
    onInsideChanged: if (!inside) leave.restart()
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onEntered: { root.peek = true; leave.stop(); }
        onExited: leave.restart()
    }
    Timer { id: leave; interval: 450; onTriggered: if (!root.inside) root.peek = false }
}
