import QtQuick

// A button with a word on it.
Rectangle {
    id: root
    property alias text: label.text
    property bool main: false
    signal clicked
    width: label.implicitWidth + 32; height: 36; radius: 12
    opacity: enabled ? 1 : 0.45
    color: main ? (hit.containsMouse ? Qt.lighter(Theme.copper, 1.1) : Theme.copper) : hit.containsMouse ? "#38f7dcc0" : Theme.active
    Accessible.role: Accessible.Button
    Accessible.name: text
    Text { id: label; anchors.centerIn: parent; color: root.main ? "#231710" : Theme.ink; font { family: Theme.font; pixelSize: 15; weight: Font.Medium } }
    MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked() }
}
