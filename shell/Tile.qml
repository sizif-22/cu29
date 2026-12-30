import QtQuick
import QtQuick.Effects
import Quickshell

// An app icon in one of the three copper tones.
Rectangle {
    id: root
    property string glyph           // a line icon of ours, when the app's own is not on this computer
    property string icon            // the app's own icon, as it is installed here
    property string letter
    property int tone: 0
    // The one-color line version, when the app has one.
    readonly property bool tinted: Prefs.icons !== "color"
    // These have a mask that Qt cannot draw: they would be plain squares.
    readonly property bool masked: ["org.gnome.Decibels", "org.gnome.Snapshot", "org.gnome.Loupe"].includes(icon) || !tinted && icon === "org.gnome.Connections"
    // The terminal keeps our logo, whatever program is behind it.
    readonly property bool own: icon !== "" && glyph !== "term" && (glyph === "" || Prefs.icons !== "lines" && !masked)
    readonly property string simple: own && tinted && !icon.startsWith("/") ? Quickshell.iconPath(icon + "-symbolic", true) : ""
    readonly property string source: simple !== "" ? simple : !own ? "" : icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon, true)
    readonly property bool found: source !== "" && picture.status !== Image.Error
    radius: width * 0.28
    color: Theme.tiles[tone % Theme.tiles.length]
    // Light from above.
    gradient: Gradient {
        GradientStop { position: 0; color: Qt.lighter(root.color, 1.28) }
        GradientStop { position: 1; color: Qt.darker(root.color, 1.08) }
    }

    Icon { visible: root.glyph !== "" && !root.found; anchors.centerIn: parent; name: root.glyph; size: Math.round(root.width * 0.56); stroke: 1.9; color: Theme.glyph }
    Image {
        id: picture
        visible: root.found
        anchors.centerIn: parent
        width: Math.round(root.width * (root.simple !== "" ? 0.48 : 0.62)); height: width
        sourceSize: Qt.size(width * 2, height * 2)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        source: root.source
        // One warm tone, so other apps' colors do not break the palette.
        layer.enabled: root.tinted
        layer.effect: MultiEffect { brightness: root.simple !== "" ? 1 : 0.1; colorization: 1; colorizationColor: root.simple !== "" ? Theme.glyph : Theme.cream }
    }
    Text {
        visible: root.glyph === "" && !root.found
        anchors.centerIn: parent
        text: root.letter
        color: Theme.glyph
        font { family: Theme.font; pixelSize: Math.round(root.width * 0.42); weight: Font.Medium }
    }
}
