import QtQuick

// The player: the picture, the song, where it is and the buttons.
Sheet {
    id: root
    open: Media.on !== "" && Media.on === screen?.name
    panelWidth: 380
    panelHeight: all.implicitHeight + 36
    onDismissed: Media.on = ""
    onOpenChanged: if (open) all.forceActiveFocus()

    Column {
        id: all
        x: 18; y: 18
        width: parent.width - 36
        spacing: 16
        focus: true
        Keys.onEscapePressed: Media.on = ""
        Keys.onSpacePressed: Media.toggle()

        // Click the picture or the names to go to where it plays.
        Row {
            width: parent.width; spacing: 16
            Cover {
                id: cover
                width: 96; height: 96; radius: 16
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - cover.width - parent.spacing; spacing: 4
                Line { text: Media.title; wrapMode: Text.Wrap; maximumLineCount: 2; color: Theme.cream; font { pixelSize: 18; weight: Font.DemiBold } }
                Line { visible: text !== ""; text: Media.artist; color: Theme.ink }
                Line { visible: text !== ""; text: Media.app ? Apps.info(Media.app).name : Media.player?.identity ?? ""; color: Theme.dim; font.pixelSize: 14 }
            }
            TapHandler { onTapped: Media.open() }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
        }
        Item {
            visible: Media.timed
            width: parent.width; height: 34
            readonly property real part: Media.timed ? Math.max(0, Math.min(1, (Media.player?.position ?? 0) / Media.length)) : 0
            Rectangle { y: 7; width: parent.width; height: 6; radius: 3; color: "#24f7dcc0" }
            Rectangle { y: 7; width: Math.max(6, parent.width * parent.part); height: 6; radius: 3; color: Theme.copper }
            Rectangle { visible: Media.player?.canSeek ?? false; y: 3; x: (parent.width - width) * parent.part; width: 14; height: 14; radius: 7; color: Theme.cream }
            Time { anchors { left: parent.left; bottom: parent.bottom } text: Media.clock(Media.player?.position ?? 0) }
            Time { anchors { right: parent.right; bottom: parent.bottom } text: Media.clock(Media.length) }
            MouseArea { width: parent.width; height: 20; enabled: Media.player?.canSeek ?? false; onClicked: e => Media.seek(e.x / width) }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 14
            Press { id: back; icon: "skipBack"; name: Media.tipBack; enabled: Media.player?.canGoPrevious ?? false; onClicked: Media.previous() }
            Press { id: play; main: true; icon: Media.playing ? "pause" : "play"; name: Media.tipPlay; enabled: Media.player?.canTogglePlaying ?? false; onClicked: Media.toggle() }
            Press { id: skip; icon: "skip"; name: Media.tipNext; enabled: Media.player?.canGoNext ?? false; onClicked: Media.next() }
        }
    }

    Tip {
        readonly property var over: [back, play, skip].find(b => b.hovered) ?? null
        screen: root.screen
        distance: 50 + root.panelHeight + 8
        centerX: over ? root.left + over.mapToItem(all, over.width / 2, 0).x + all.x : 0
        text: root.open ? over?.name ?? "" : ""
    }

    component Line: Text { width: parent?.width ?? 0; elide: Text.ElideRight; textFormat: Text.PlainText; horizontalAlignment: Text.AlignLeft; font { family: Theme.font; pixelSize: 15 } }
    component Time: Text { color: Theme.dim; font { family: Theme.font; pixelSize: 13; features: ({ "tnum": 1 }) } }
    component Press: Rectangle {
        id: button
        property bool main: false
        property string icon
        property string name
        signal clicked
        readonly property bool hovered: hit.containsMouse
        width: 48; height: 48; radius: 24
        opacity: enabled ? 1 : 0.35
        color: main ? (hit.containsMouse ? Qt.lighter(Theme.on, 1.2) : Theme.on) : hit.containsMouse ? Theme.hover : "transparent"
        scale: hit.pressed ? 0.94 : 1
        Behavior on scale { NumberAnimation { duration: 120 } }
        Accessible.role: Accessible.Button
        Accessible.name: name
        Icon { anchors.centerIn: parent; name: button.icon; size: 24; color: Theme.glyph }
        MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; onClicked: button.clicked() }
    }
}
