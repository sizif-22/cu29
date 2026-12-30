import QtQuick

Rectangle {
    id: root
    property bool on: false
    signal toggled
    width: 46; height: 26; radius: 13
    color: on ? Theme.copper : "#30f7dcc0"
    opacity: enabled ? 1 : 0.45
    Accessible.role: Accessible.CheckBox
    Accessible.checked: on
    Behavior on color { ColorAnimation { duration: 160 } }
    Rectangle {
        y: 3; x: root.on ? 23 : 3; width: 20; height: 20; radius: 10; color: Theme.cream
        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    }
    MouseArea { anchors.fill: parent; onClicked: root.toggled() }
}
