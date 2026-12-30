import QtQuick

// An icon and a line to drag. The wheel works too.
Item {
    id: root
    property alias icon: glyph.name
    property string label
    property real level: 0          // 0..most
    property real most: 1           // more than 1 for sound that may go over 100%: a mark shows where that is
    signal moved(real to)
    signal iconClicked
    height: 34
    Accessible.role: Accessible.Slider
    Accessible.name: label

    Rectangle {
        width: 34; height: 34; radius: 10
        color: press.containsMouse ? Theme.hover : "transparent"
        Icon { id: glyph; anchors.centerIn: parent; size: 20 }
        MouseArea { id: press; anchors.fill: parent; hoverEnabled: true; onClicked: root.iconClicked() }
    }
    Item {
        id: track
        anchors { left: parent.left; leftMargin: 46; right: number.left; rightMargin: 14; verticalCenter: parent.verticalCenter }
        height: 34
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6; radius: 3; color: "#24f7dcc0" }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.max(6, parent.width * root.level / root.most); height: 6; radius: 3; color: Theme.copper }
        Rectangle { visible: root.most > 1; anchors.verticalCenter: parent.verticalCenter; x: 8 + (parent.width - 16) / root.most - 1; width: 2; height: 12; radius: 1; color: Theme.dim }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; x: (parent.width - width) * root.level / root.most; width: 16; height: 16; radius: 8; color: Theme.cream }
        MouseArea {
            anchors.fill: parent
            function at(x) { root.moved(Math.max(0, Math.min(1, x / width)) * root.most); }
            onPressed: e => at(e.x)
            onPositionChanged: e => at(e.x)
            onWheel: w => { if (w.angleDelta.y !== 0) root.moved(Math.max(0, Math.min(root.most, root.level + (w.angleDelta.y > 0 ? 0.05 : -0.05)))); }
        }
    }
    Text {
        id: number
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: 38; horizontalAlignment: Text.AlignRight
        text: Math.round(root.level * 100) + "%"
        color: Theme.dim
        font { family: Theme.font; pixelSize: 14; features: ({ "tnum": 1 }) }
    }
}
