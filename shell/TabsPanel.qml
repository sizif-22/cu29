import QtQuick
import Quickshell

// Rename, reorder, add and remove the tabs of the top bar.
Sheet {
    id: root
    open: Tabs.on !== "" && Tabs.on === screen?.name
    panelWidth: 372
    panelHeight: all.implicitHeight + 34
    fromX: centerX
    onDismissed: Tabs.on = ""
    onOpenChanged: if (open) all.forceActiveFocus()

    Column {
        id: all
        x: 18; y: 18
        width: parent.width - 36
        spacing: 12
        focus: true
        Keys.onEscapePressed: Tabs.on = ""

        Item {
            width: parent.width; height: 34
            Small { id: back; anchors.verticalCenter: parent.verticalCenter; x: -6; icon: "back"; tip: "Back to the user menu"; onClicked: Menu.on = root.screen.name }
            Text { anchors { left: back.right; leftMargin: 6; verticalCenter: parent.verticalCenter } text: "Tabs"; color: Theme.cream; font { family: Theme.font; pixelSize: 19; weight: Font.DemiBold } }
        }
        Column {
            width: parent.width
            spacing: 6
            Repeater {
                model: ScriptModel { values: Tabs.list.map(t => t.id) }
                Item {
                    id: line
                    required property string modelData
                    required property int index
                    readonly property int open: Tabs.windows(modelData).length
                    property bool sure: false
                    width: parent.width; height: 42
                    Field {
                        id: name
                        anchors { left: parent.left; right: tools.left; rightMargin: 6 }
                        hint: "Name of this tab"
                        input.maximumLength: 18
                        function reset() { text = Tabs.label(line.modelData); }
                        function keep() { Tabs.rename(line.modelData, text); reset(); }
                        Component.onCompleted: { reset(); if (Tabs.fresh === line.modelData) start.start(); }
                        Timer { id: start; interval: 60; onTriggered: { name.input.forceActiveFocus(); name.input.selectAll(); } }
                        Connections { target: Tabs; function onListChanged() { if (!name.input.activeFocus) name.reset(); } }
                        input.onActiveFocusChanged: if (input.activeFocus) input.selectAll(); else keep();
                        onAccepted: { keep(); all.forceActiveFocus(); }
                        onCancelled: { reset(); all.forceActiveFocus(); }
                    }
                    Row {
                        id: tools
                        anchors { right: parent.right; rightMargin: -6 }
                        height: 40
                        Small { icon: "down1"; turn: 180; tip: "Move left"; enabled: line.index > 0; onClicked: Tabs.move(line.modelData, -1) }
                        Small { icon: "down1"; tip: "Move right"; enabled: line.index < Tabs.list.length - 1; onClicked: Tabs.move(line.modelData, 1) }
                        // With windows on it, removing takes a second click.
                        Small {
                            icon: "x"; tip: "Remove this tab"; hot: line.sure; enabled: Tabs.list.length > 1
                            onClicked: if (line.open && !line.sure) { line.sure = true; calm.restart(); } else Tabs.remove(line.modelData)
                        }
                    }
                    Timer { id: calm; interval: 3500; onTriggered: line.sure = false }
                }
            }
        }
        Text { visible: Tabs.list.length > Tabs.shown; width: parent.width; wrapMode: Text.Wrap; text: "The top bar shows the first " + Tabs.shown + ". The others open with Super and their number."; color: Theme.dim; font { family: Theme.font; pixelSize: 13 } }
        Rectangle {
            visible: Tabs.list.length < Tabs.most
            width: parent.width; height: 42; radius: 12
            color: plus.containsMouse ? Theme.active : "#14f7dcc0"
            Accessible.role: Accessible.Button
            Accessible.name: "Add a tab"
            Row {
                anchors.centerIn: parent; spacing: 9
                Icon { anchors.verticalCenter: parent.verticalCenter; name: "plus"; size: 17; color: Theme.ink }
                Text { anchors.verticalCenter: parent.verticalCenter; text: "Add a tab"; color: Theme.ink; font { family: Theme.font; pixelSize: 15 } }
            }
            MouseArea { id: plus; anchors.fill: parent; hoverEnabled: true; onClicked: Tabs.add() }
        }
    }

    component Small: Rectangle {
        id: small
        property alias icon: sign.name
        property alias turn: sign.rotation
        property string tip
        property bool hot: false
        signal clicked
        width: 34; height: 40; radius: 11
        color: hot ? Theme.copper : over.containsMouse ? Theme.active : "transparent"
        opacity: enabled ? 1 : 0.3
        Accessible.role: Accessible.Button
        Accessible.name: tip
        Icon { id: sign; anchors.centerIn: parent; size: 17; color: small.hot ? "#231710" : Theme.ink }
        MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; onClicked: small.clicked() }
    }
}
