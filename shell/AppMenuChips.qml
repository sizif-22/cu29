import QtQuick

// A line with a few choices on the right.
Item {
    id: root
    property alias icon: mark.name
    property alias text: word.text
    property var choices: []        // [{ text, value }]
    signal picked(var value)
    width: parent?.width ?? 0; height: 40
    Icon { id: mark; x: 11; anchors.verticalCenter: parent.verticalCenter; size: 18 }
    Text { id: word; anchors { left: mark.right; leftMargin: 12; right: row.left; rightMargin: 8; verticalCenter: parent.verticalCenter } elide: Text.ElideRight; color: Theme.ink; font { family: Theme.font; pixelSize: 15 } }
    Row {
        id: row
        anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
        spacing: 5
        Repeater {
            model: root.choices
            Rectangle {
                id: chip
                required property var modelData
                width: label.implicitWidth + 20; height: 28; radius: 10
                color: over.containsMouse ? Theme.on : Theme.active
                Accessible.role: Accessible.Button
                Accessible.name: root.text + " " + modelData.text
                Text { id: label; anchors.centerIn: parent; text: chip.modelData.text; color: over.containsMouse ? Theme.glyph : Theme.ink; font { family: Theme.font; pixelSize: 13; weight: Font.Medium } }
                MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; onClicked: root.picked(chip.modelData.value) }
            }
        }
    }
}
