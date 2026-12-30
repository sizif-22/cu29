import QtQuick
import Quickshell
import Quickshell.Wayland

// The gauges and the dot clock. A surface of its own, above the wallpaper and below the windows.
PanelWindow {
    id: desk
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "cu29-desk"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true }
    implicitWidth: 560
    color: "transparent"
    mask: Region {}

    Column {
        anchors { left: parent.left; leftMargin: 56; verticalCenter: parent.verticalCenter }
        spacing: 44
        Gauge { label: "CPU"; level: Readings.cpu; value: Math.round(Readings.cpu * 100) + "%"; trouble: Readings.cpuTrouble }
        Gauge { label: "GPU"; visible: Readings.gpuKnown; level: Readings.gpu; value: Math.round(Readings.gpu * 100) + "%"; trouble: Readings.gpuTrouble }
        Gauge { label: "RAM"; level: Readings.memory; value: Readings.memoryGb.toFixed(1) + " GB"; trouble: Readings.memoryTrouble }
        Gauge { label: "Swap"; level: Readings.swap; value: Readings.swapGb.toFixed(1) + " GB"; trouble: Readings.swapTrouble }
        // Square root scale to 12.5 MB/s, so everyday traffic is still visible.
        Gauge { label: "Network"; level: Math.sqrt(Readings.network / 12.5e6); value: Readings.rate(Readings.network) }
    }

    Column {
        id: time
        readonly property var locale: Qt.locale("en_US")
        x: 304
        y: Math.round((parent.height - 1080) / 2) + 326
        spacing: 52
        Dots { id: digits; text: Qt.formatDateTime(clock.date, "HH:mm") }
        Item {
            width: digits.implicitWidth; height: day.height
            Text {
                anchors { left: parent.left; bottom: parent.bottom }
                text: time.locale.toString(clock.date, "d MMMM")
                color: Theme.ink
                font { family: Theme.font; pixelSize: 19; weight: Font.Medium }
            }
            Column {
                id: day
                anchors.right: parent.right
                spacing: 3 * 9.35
                Repeater {
                    model: time.locale.toString(clock.date, "ddd").toUpperCase().split("")
                    Dots { required property string modelData; text: modelData; color: Theme.copper }
                }
            }
        }
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }
}
