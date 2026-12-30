import QtQuick
import QtQuick.Effects
import Quickshell

// An app icon in one of the three copper tones.
Rectangle {
    id: root
    property string glyph
    property string icon            // the app's own icon, used when there is no glyph
    property string letter
    property int tone: 0
    // The one-color line version, when the app has one.
    readonly property string simple: glyph === "" && icon !== "" ? Quickshell.iconPath(icon + "-symbolic", true) : ""
    readonly property string source: simple !== "" ? simple : glyph === "" && icon !== "" ? Quickshell.iconPath(icon, true) : ""
    radius: width * 0.28
    color: Theme.tiles[tone % Theme.tiles.length]
    // Light from above.
    gradient: Gradient {
        GradientStop { position: 0; color: Qt.lighter(root.color, 1.28) }
        GradientStop { position: 1; color: Qt.darker(root.color, 1.08) }
    }

    Icon { visible: root.glyph !== ""; anchors.centerIn: parent; name: root.glyph; size: Math.round(root.width * 0.56); stroke: 1.9; color: Theme.glyph }
    Image {
        visible: root.source !== ""
        anchors.centerIn: parent
        width: Math.round(root.width * (root.simple !== "" ? 0.48 : 0.62)); height: width
        sourceSize: Qt.size(width * 2, height * 2)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        source: root.source
        // One warm tone, so other apps' colors do not break the palette.
        layer.enabled: true
        layer.effect: MultiEffect { brightness: root.simple !== "" ? 1 : 0.1; colorization: 1; colorizationColor: root.simple !== "" ? Theme.glyph : Theme.cream }
    }
    Text {
        visible: root.glyph === "" && root.source === ""
        anchors.centerIn: parent
        text: root.letter
        color: Theme.glyph
        font { family: Theme.font; pixelSize: Math.round(root.width * 0.42); weight: Font.Medium }
    }
}
