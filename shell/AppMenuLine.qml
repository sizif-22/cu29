import QtQuick

Rectangle {
    id: root
    property alias icon: mark.name
    property alias text: word.text
    property string note            // small, on the right
    property string count           // new messages
    property bool hot: false
    property bool pinnable: false
    property bool pinned: false
    signal clicked
    signal pin
    readonly property bool over: hit.containsMouse || tack.containsMouse
    width: parent?.width ?? 0; height: 38; radius: 12
    color: hot ? Theme.copper : over ? Theme.active : "transparent"
    Accessible.role: Accessible.MenuItem
    Accessible.name: text + (count ? ", " + count + " new" : "")
    Icon { id: mark; x: 11; anchors.verticalCenter: parent.verticalCenter; size: 18; color: root.hot ? "#231710" : Theme.ink }
    Text { id: word; anchors { left: mark.right; leftMargin: 12; right: side.left; rightMargin: 10; verticalCenter: parent.verticalCenter } elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft; textFormat: Text.PlainText; color: root.hot ? "#231710" : Theme.ink; font { family: Theme.font; pixelSize: 15 } }
    MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked() }
    Item {
        id: side
        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
        width: root.pinnable && root.over ? 28 : root.count ? badge.width : root.note ? Math.min(124, small.implicitWidth) + 3 : 0
        height: 28
        Text { id: small; visible: !root.count && !(root.pinnable && root.over); anchors { fill: parent; rightMargin: 3 } verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignRight; elide: Text.ElideLeft; textFormat: Text.PlainText; text: root.note; color: Theme.dim; font { family: Theme.font; pixelSize: 13 } }
        Rectangle {
            id: badge
            visible: root.count !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(22, number.implicitWidth + 12); height: 22; radius: 11
            color: Theme.copper
            Text { id: number; anchors.centerIn: parent; text: root.count; color: "#231710"; font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold } }
        }
        Rectangle {
            visible: root.pinnable && root.over
            anchors.fill: parent; radius: 9
            color: tack.containsMouse ? Theme.on : "transparent"
            Icon { anchors.centerIn: parent; size: 16; name: root.pinned ? "unpin" : "pin2"; color: Theme.cream }
            MouseArea { id: tack; anchors.fill: parent; enabled: root.pinnable; hoverEnabled: true; onClicked: root.pin() }
        }
    }
}
