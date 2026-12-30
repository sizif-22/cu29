import QtQuick
import QtQuick.Shapes

// A line icon from Icons.qml, or a filled mark from Logos.qml.
Shape {
    id: root
    property string name
    property color color: Theme.ink
    property real size: 20
    property real stroke: 1.8       // of the line icons only
    readonly property var logo: Logos.marks[name] ?? null
    readonly property size fit: Qt.size(size / 24, size / 24)
    width: size; height: size
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        strokeColor: root.color
        strokeWidth: root.logo ? -1 : root.stroke * root.size / 24
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        scale: root.fit
        PathSvg { path: root.logo ? "M0 0" : Icons.paths[root.name] ?? "M0 0" }
    }
    ShapePath {
        strokeWidth: -1
        fillColor: root.logo?.soft ? Qt.alpha(root.color, root.color.a * 0.5) : "transparent"
        scale: root.fit
        PathSvg { path: root.logo?.soft ?? "M0 0" }
    }
    ShapePath {
        strokeWidth: -1
        fillColor: root.logo ? root.color : "transparent"
        fillRule: ShapePath.OddEvenFill
        scale: root.fit
        PathSvg { path: root.logo?.fill ?? "M0 0" }
    }
}
