import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets

// The picture of a song, printed on a CD. It turns while the song plays and stops where it is when paused.
Item {
    id: cd
    readonly property int tick: 50  // milliseconds between two steps: larger is lighter on the battery
    property bool still: false      // out of sight, no need to turn
    property real turn: 0
    readonly property real edge: Math.max(1, width * 0.035)
    Timer { interval: cd.tick; repeat: true; running: Media.playing && !cd.still && cd.visible; onTriggered: cd.turn = (cd.turn + cd.tick * 0.06) % 360 }     // 6 seconds a round

    Item {
        anchors.fill: parent
        rotation: cd.turn
        // The silver edge.
        Rectangle { anchors.fill: parent; radius: width / 2; antialiasing: true; gradient: Gradient { GradientStop { position: 0; color: "#e9e4df" } GradientStop { position: 0.5; color: "#8d8681" } GradientStop { position: 1; color: "#d8d0ca" } } }
        ClippingRectangle {
            anchors { fill: parent; margins: cd.edge }
            radius: width / 2
            color: Theme.on
            Icon { visible: art.status !== Image.Ready; anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: parent.height * 0.08 } name: "music"; size: Math.round(parent.width * 0.26); color: Theme.glyph }
            Image { id: art; anchors.fill: parent; source: Media.art; sourceSize: Qt.size(256, 256); fillMode: Image.PreserveAspectCrop; smooth: true; mipmap: true; asynchronous: true; retainWhileLoading: true }
        }
        Rectangle { anchors { fill: parent; margins: cd.edge * 0.6 } radius: width / 2; antialiasing: true; color: "transparent"; border { width: Math.max(0.8, cd.edge * 0.6); color: "#b8b0aa" } }     // smooths the seam
        // The clear ring in the middle, and the hole.
        Rectangle { anchors.centerIn: parent; width: cd.width * 0.3; height: width; radius: width / 2; antialiasing: true; color: "#c8d9d2cc"; border { width: Math.max(0.6, cd.width * 0.008); color: "#80ffffff" } }
        Rectangle { visible: cd.width > 40; anchors.centerIn: parent; width: cd.width * 0.2; height: width; radius: width / 2; antialiasing: true; color: "transparent"; border { width: 1; color: "#50000000" } }
        Rectangle { anchors.centerIn: parent; width: cd.width * 0.13; height: width; radius: width / 2; antialiasing: true; color: "#1b1613" }
    }
    // The light stays where it is while the disc turns under it.
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillRule: ShapePath.OddEvenFill
            fillGradient: ConicalGradient {
                centerX: cd.width / 2; centerY: cd.height / 2; angle: 20
                GradientStop { position: 0.00; color: "#00ffffff" }
                GradientStop { position: 0.07; color: "#38bfe6ff" }
                GradientStop { position: 0.11; color: "#70ffffff" }
                GradientStop { position: 0.15; color: "#38ffd9b0" }
                GradientStop { position: 0.22; color: "#00ffffff" }
                GradientStop { position: 0.50; color: "#00ffffff" }
                GradientStop { position: 0.57; color: "#30d6c2ff" }
                GradientStop { position: 0.61; color: "#60ffffff" }
                GradientStop { position: 0.65; color: "#30b8ffd9" }
                GradientStop { position: 0.72; color: "#00ffffff" }
                GradientStop { position: 1.00; color: "#00ffffff" }
            }
            PathAngleArc { centerX: cd.width / 2; centerY: cd.height / 2; radiusX: cd.width / 2; radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
            PathAngleArc { centerX: cd.width / 2; centerY: cd.height / 2; radiusX: cd.width * 0.15; radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
        }
    }
}
