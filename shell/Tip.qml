import QtQuick
import Quickshell
import Quickshell.Wayland

// A small label next to the thing under the pointer. It is its own surface and
// not a PopupWindow: changing a popup's anchor item crashes Quickshell 0.2.1.
PanelWindow {
    id: root
    property real centerX: 0        // on the screen
    property string text
    property bool above: false
    property int distance: 0        // from the screen edge
    visible: text !== ""
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "cu29-tip"
    exclusionMode: ExclusionMode.Ignore
    anchors { left: true; top: !above; bottom: above }
    margins { left: Math.round(centerX - implicitWidth / 2); top: distance; bottom: distance }
    implicitWidth: Math.ceil(label.implicitWidth) + 24
    implicitHeight: 32
    color: "transparent"
    mask: Region {}
    Rectangle {
        anchors.fill: parent
        radius: 10; color: Theme.card
        Text { id: label; anchors.centerIn: parent; text: root.text; color: Theme.ink; font { family: Theme.font; pixelSize: 14 } }
    }
}
