import QtQuick

// One line to type in.
Rectangle {
    id: root
    property alias text: input.text
    property alias echoMode: input.echoMode
    property alias input: input
    property string hint
    property bool wrong: false
    signal accepted
    signal cancelled
    height: 40; radius: 12
    color: "#17f7dcc0"
    border { width: input.activeFocus ? 1.5 : 0; color: Theme.copper }
    TextInput {
        id: input
        anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
        verticalAlignment: TextInput.AlignVCenter
        passwordCharacter: "\u2022"
        clip: true
        color: Theme.ink; selectionColor: Theme.copper
        font { family: Theme.font; pixelSize: 15 }
        Accessible.name: root.hint
        onAccepted: root.accepted()
        Keys.onEscapePressed: root.cancelled()
        Text { visible: !input.text; anchors.verticalCenter: parent.verticalCenter; text: root.hint; color: root.wrong ? "#ff8a5c" : Theme.dim; font: input.font }
    }
}
