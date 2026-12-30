import QtQuick
import Quickshell
import Quickshell.Wayland

// The astronaut (drawn by art/, see art/README.md). Nothing here may change while
// running: niri blurs this surface once for the glass and reuses it.
PanelWindow {
    id: desk
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "cu29-wallpaper"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: Theme.ground

    Image { anchors.fill: parent; fillMode: Image.PreserveAspectCrop; source: Qt.resolvedUrl("wallpaper/astronaut.png") }
}
