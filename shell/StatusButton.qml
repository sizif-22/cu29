import QtQuick

Rectangle {
    id: root
    property alias icon: glyph.name
    property string tip
    property bool trouble: false
    property bool held: false       // its menu is open
    readonly property alias hovered: mouse.containsMouse
    signal clicked
    signal scrolled(int direction)
    width: 29; height: 26; radius: 8
    color: held ? Theme.active : mouse.containsMouse ? Theme.hover : "transparent"
    Accessible.role: Accessible.Button
    Accessible.name: tip

    Icon { id: glyph; anchors.centerIn: parent; size: 17; color: root.trouble ? Theme.accent : Theme.ink }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
        onWheel: wheel => { if (wheel.angleDelta.y !== 0) root.scrolled(wheel.angleDelta.y > 0 ? 1 : -1); }
    }
}
