import QtQuick
import QtQuick.Shapes

// The battery in the bar. Charging: copper with a bolt. Low: hot orange with a mark, and it beats when nearly empty.
Rectangle {
    id: root
    readonly property alias hovered: mouse.containsMouse
    readonly property string tip: (Power.plugged ? (Power.percent >= 99 ? "Full, " : "Charging, ") : Power.low ? "Low, " : "Battery ") + Power.percent + "%"
    readonly property color hot: "#ff6f3c"
    width: 32; height: 26; radius: 8
    color: mouse.containsMouse ? Theme.hover : "transparent"
    Accessible.role: Accessible.StaticText
    Accessible.name: tip

    Item {
        id: cell
        anchors.centerIn: parent
        width: 21.5; height: 11
        SequentialAnimation on opacity {
            running: Power.empty
            loops: Animation.Infinite
            onRunningChanged: if (!running) cell.opacity = 1
            NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
        }
        Rectangle {
            width: 19; height: 11; radius: 3.5
            color: "transparent"
            border { width: 1.3; color: Power.low ? root.hot : "#a8ece5df" }
            Rectangle {
                x: 2.4; y: 2.4; height: 6.2; radius: 1.6
                width: Math.max(2, 14.2 * Math.min(1, Power.percent / 100))
                color: Power.low ? root.hot : Power.plugged ? Theme.copper : Theme.ink
                Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 300 } }
            }
        }
        Rectangle { x: 19.9; y: 3.4; width: 1.5; height: 4.2; radius: 0.75; color: Power.low ? root.hot : "#a8ece5df" }
        // The bolt, with a dark edge so it reads on any level.
        Shape {
            anchors { horizontalCenter: parent.horizontalCenter; horizontalCenterOffset: -1.2; verticalCenter: parent.verticalCenter }
            width: 12; height: 17
            preferredRendererType: Shape.CurveRenderer
            scale: Power.plugged ? 0.84 : 0
            visible: scale > 0
            Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 2.2 } }
            ShapePath {
                fillColor: Theme.glyph
                strokeColor: "#1b1613"
                strokeWidth: 1.8
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: "M7.200 1L1.800 9.600H5.600L4.600 16L10.200 7.200H6.400Z" }
            }
        }
        Text { visible: Power.low; anchors { horizontalCenter: parent.horizontalCenter; horizontalCenterOffset: 2; verticalCenter: parent.verticalCenter } text: "!"; color: root.hot; font { family: Theme.font; pixelSize: 10; weight: Font.Bold } }
    }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true }
}
