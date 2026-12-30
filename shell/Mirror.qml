import QtQuick
import Quickshell
import Quickshell.Wayland

// The second screen shows what is on the laptop's. niri cannot do that itself, so this is a live picture of it over everything.
PanelWindow {
    id: root
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "cu29-mirror"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "black"
    ScreencopyView {
        anchors.centerIn: parent
        constraintSize: Qt.size(root.width, root.height)
        captureSource: Quickshell.screens.find(s => s.name === Screens.own?.id) ?? null
        live: true; paintCursor: true
    }
}
