import QtQuick

// One of a few answers, or a small button with an icon.
Rectangle {
    id: root
    property alias text: label.text
    property string glyph
    property bool on: false
    signal clicked
    width: Math.min(260, line.implicitWidth + 26); height: 34; radius: 11
    color: on ? Theme.on : hit.containsMouse ? "#2cf7dcc0" : "#17f7dcc0"
    Accessible.role: Accessible.Button
    Accessible.name: text
    Row {
        id: line
        anchors.centerIn: parent; spacing: 8
        Icon { visible: root.glyph !== ""; anchors.verticalCenter: parent.verticalCenter; name: root.glyph; size: 16; color: root.on ? Theme.glyph : Theme.dim }
        Text { id: label; width: Math.min(implicitWidth, 212); elide: Text.ElideRight; textFormat: Text.PlainText; color: root.on ? Theme.glyph : Theme.ink; font { family: Theme.font; pixelSize: 14 } }
    }
    MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked() }
}
