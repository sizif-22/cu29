import QtQuick
import QtQuick.Shapes

Row {
    id: root
    property string label
    property string value
    property real level: 0          // 0..1
    property bool trouble: false
    readonly property color tone: trouble ? Theme.accent : Theme.copper
    property real shown: Math.max(0.012, Math.min(1, level))
    spacing: 18

    Shape {
        width: 84; height: 84
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Theme.track; strokeWidth: 7; fillColor: "transparent"
            PathAngleArc { centerX: 42; centerY: 42; radiusX: 36; radiusY: 36; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeColor: root.tone; strokeWidth: 7; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: 42; centerY: 42; radiusX: 36; radiusY: 36; startAngle: -90; sweepAngle: 360 * root.shown }
        }
    }
    Column {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        Text { text: root.value; color: root.trouble ? Theme.accent : Theme.ink; font { family: Theme.font; pixelSize: 21; weight: Font.Medium; features: ({ "tnum": 1 }) } }
        Text { text: root.label; color: Theme.dim; font { family: Theme.font; pixelSize: 16 } }
    }
}
