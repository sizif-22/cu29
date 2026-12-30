import QtQuick
import Quickshell.Widgets

// The picture of a song, or a note when there is none. On the bar it is a CD: Disc.qml.
ClippingRectangle {
    color: Theme.on
    Icon { visible: art.status !== Image.Ready; anchors.centerIn: parent; name: "music"; size: Math.round(parent.width * 0.6); color: Theme.glyph }
    Image { id: art; anchors.fill: parent; source: Media.art; sourceSize: Qt.size(256, 256); fillMode: Image.PreserveAspectCrop; asynchronous: true; retainWhileLoading: true }
}
