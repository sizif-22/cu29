import QtQuick
import Quickshell

// Opens from the clock: weather, prayer times, a calendar, the day's meetings and unread mail.
// Escape or a click outside closes it.
Sheet {
    id: root
    open: Day.on !== "" && Day.on === screen?.name
    panelWidth: 820
    panelHeight: all.implicitHeight + 44
    onDismissed: Day.on = ""

    Column {
        id: all
        x: 22; y: 22
        width: parent.width - 44
        spacing: 20
        focus: true
        Keys.onEscapePressed: Day.on = ""

        // ----------------------------------------------------- weather
        Item {
            width: parent.width; height: 68
            Row {
                visible: Day.weather !== null
                anchors.verticalCenter: parent.verticalCenter
                spacing: 16
                Icon { anchors.verticalCenter: parent.verticalCenter; name: Day.weather?.icon ?? "cloud"; size: 50; stroke: 1.4; color: Theme.copper }
                Label { anchors.verticalCenter: parent.verticalCenter; text: (Day.weather?.now ?? 0) + "°"; color: Theme.cream; font.pixelSize: 46 }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Label { text: Day.weather?.words ?? ""; font.pixelSize: 17; font.weight: Font.Medium }
                    Label { text: Day.weather ? "Feels like " + Day.weather.feels + "°" : ""; color: Theme.dim }
                    // The city of the weather and the prayer times (day.py place).
                    Row {
                        spacing: 5
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: "pin"; size: 14; color: Theme.copper }
                        Label { text: Day.weather ? [Day.weather.place, Day.weather.country].filter(t => t).join(", ") : ""; font.pixelSize: 13; color: Theme.dim }
                    }
                }
            }
            Label { visible: Day.weather === null; anchors.verticalCenter: parent.verticalCenter; text: "Getting the weather"; color: Theme.dim }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                Repeater {
                    model: Day.weather?.days.slice(1) ?? []
                    Column {
                        id: ahead
                        required property var modelData
                        width: 78
                        spacing: 4
                        Label { anchors.horizontalCenter: parent.horizontalCenter; text: Day.english.toString(new Date(ahead.modelData.date + "T12:00"), "ddd"); color: Theme.dim; font.pixelSize: 13 }
                        Icon { anchors.horizontalCenter: parent.horizontalCenter; name: ahead.modelData.icon; size: 21 }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 6
                            Label { text: ahead.modelData.high + "°"; font.pixelSize: 13 }
                            Label { text: ahead.modelData.low + "°"; font.pixelSize: 13; color: Theme.dim }
                        }
                    }
                }
            }
        }

        // ----------------------------------------------------- prayers
        Rectangle {
            visible: Day.nextPrayer !== null
            width: parent.width; height: 64; radius: 16
            color: "#10f7dcc0"
            Row {
                anchors { fill: parent; margins: 5 }
                Repeater {
                    model: Day.names
                    Rectangle {
                        id: prayer
                        required property string modelData
                        required property int index
                        readonly property bool next: Day.nextPrayer?.index === index
                        // After Isha the row shows tomorrow, so nothing is past then.
                        readonly property bool past: !Day.nextPrayer?.tomorrow && index < (Day.nextPrayer?.index ?? 0)
                        width: parent.width / 5; height: parent.height; radius: 12
                        color: next ? Theme.on : "transparent"
                        Column {
                            anchors.centerIn: parent
                            spacing: 1
                            Label { anchors.horizontalCenter: parent.horizontalCenter; text: prayer.modelData + (prayer.next ? " in " + Day.span(Day.nextPrayer.left) : ""); font.pixelSize: 13; color: prayer.next ? "#e8cdb5" : Theme.dim }
                            Label { anchors.horizontalCenter: parent.horizontalCenter; text: Day.nextPrayer?.times[prayer.index] ?? ""; font.pixelSize: 18; font.weight: Font.Medium; color: prayer.next ? Theme.glyph : prayer.past ? Theme.dim : Theme.ink }
                        }
                    }
                }
            }
        }

        Row {
            width: parent.width
            spacing: 32

            // ------------------------------------------------ calendar
            Column {
                id: calendar
                width: 322
                spacing: 8
                Item {
                    width: parent.width; height: 32
                    Label { x: 14; anchors.verticalCenter: parent.verticalCenter; text: Day.english.toString(Day.shown, "MMMM yyyy"); font.pixelSize: 17; font.weight: Font.Medium }
                    Row {
                        anchors { right: parent.right; rightMargin: 4 }
                        Push { icon: "previous"; label: "Previous month"; onClicked: Day.turn(-1) }
                        Push { icon: "next"; label: "Next month"; onClicked: Day.turn(1) }
                    }
                }
                Row {
                    Repeater {
                        model: { const names = ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]; return names.map((n, i) => names[(i + Day.weekStart) % 7]); }
                        Label { required property string modelData; width: 46; horizontalAlignment: Text.AlignHCenter; text: modelData; font.pixelSize: 13; color: Theme.dim }
                    }
                }
                Grid {
                    columns: 7
                    Repeater {
                        model: 42
                        Item {
                            id: day
                            required property int index
                            readonly property date date: new Date(Day.shown.getFullYear(), Day.shown.getMonth(), index + 1 - (new Date(Day.shown.getFullYear(), Day.shown.getMonth(), 1).getDay() + 7 - Day.weekStart) % 7)
                            readonly property bool inside: date.getMonth() === Day.shown.getMonth()
                            readonly property bool today: Day.same(date, Day.now)
                            readonly property bool chosen: Day.same(date, Day.picked)
                            width: 46; height: 42
                            Rectangle {
                                anchors.centerIn: parent
                                width: 38; height: 38; radius: 12
                                color: day.today ? Theme.copper : day.chosen ? Theme.active : over.containsMouse ? Theme.hover : "transparent"
                            }
                            Label { anchors.centerIn: parent; text: day.date.getDate(); color: day.today ? "#1b1613" : day.inside ? Theme.ink : "#75675d"; font.weight: day.today ? Font.DemiBold : Font.Normal }
                            Rectangle {
                                visible: Day.eventsOn(day.date).length > 0
                                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 6 }
                                width: 4; height: 4; radius: 2
                                color: day.today ? "#1b1613" : Theme.copper
                                opacity: day.inside ? 1 : 0.5
                            }
                            MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; onClicked: Day.picked = day.date }
                        }
                    }
                }
            }

            // --------------------------------------------------- inbox
            Column {
                id: inbox
                width: parent.width - calendar.width - 32
                spacing: 6
                readonly property var list: Day.eventsOn(Day.picked)
                readonly property bool isToday: Day.same(Day.picked, Day.now)
                readonly property bool connected: Day.mailState === "ok" || Day.mailState === "offline"

                Heading {
                    text: inbox.isToday ? "Today" : Day.english.toString(Day.picked, "dddd")
                    note: Day.english.toString(Day.picked, "d MMMM yyyy")
                    brief: Day.english.toString(Day.picked, "d MMM yyyy")
                    second: Day.prayers[Day.key(Day.picked)]?.hijri ?? ""
                }
                Label {
                    visible: !inbox.list.length
                    height: 40; verticalAlignment: Text.AlignVCenter; leftPadding: 12
                    width: parent.width; elide: Text.ElideRight
                    color: Theme.dim
                    text: inbox.isToday && Day.upcoming ? "Nothing today. Next: " + Day.english.toString(new Date(Day.upcoming.start), "ddd HH:mm") + ", " + Day.upcoming.title : "Nothing planned"
                }
                Flickable {
                    id: meetings
                    visible: inbox.list.length > 0
                    width: parent.width
                    // Half a row at the end shows that there is more.
                    readonly property int room: inbox.connected ? 3 : 4
                    height: inbox.list.length <= room ? contentHeight : (room + 0.5) * 52
                    // Start at the first meeting that is not over yet.
                    function settle() {
                        const first = inbox.list.findIndex(e => e.allDay ? false : e.end > Day.now.getTime());
                        contentY = Math.max(0, Math.min(contentHeight - height, inbox.isToday && first > 0 ? first * 52 : 0));
                    }
                    onContentHeightChanged: settle()
                    Connections { target: inbox; function onListChanged() { Qt.callLater(meetings.settle); } }
                    contentHeight: meetingRows.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    SmoothWheel { list: meetings; step: 80 }
                    Column {
                        id: meetingRows
                        width: parent.width
                        Repeater {
                            model: inbox.list
                            Item {
                                id: meeting
                                required property var modelData
                                readonly property bool over: !modelData.allDay && modelData.end <= Day.now.getTime()
                                readonly property bool going: !modelData.allDay && modelData.start <= Day.now.getTime() && !over
                                width: meetingRows.width; height: 52
                                opacity: over ? 0.55 : 1
                                Label {
                                    id: hour
                                    x: 12; anchors.verticalCenter: parent.verticalCenter
                                    width: 58
                                    text: meeting.modelData.allDay ? "All day" : Qt.formatTime(new Date(meeting.modelData.start), "HH:mm")
                                    color: meeting.going ? Theme.copper : Theme.ink
                                    font.pixelSize: meeting.modelData.allDay ? 14 : 16
                                    font.weight: Font.Medium
                                }
                                Column {
                                    anchors { left: hour.right; leftMargin: 6; right: join.visible ? join.left : parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                    Label { width: parent.width; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft; text: meeting.modelData.title; font.pixelSize: 15 }
                                    Label {
                                        visible: text !== ""
                                        width: parent.width; elide: Text.ElideRight
                                        text: [meeting.modelData.allDay ? "" : meeting.going ? "Now, until " + Qt.formatTime(new Date(meeting.modelData.end), "HH:mm") : "Until " + Qt.formatTime(new Date(meeting.modelData.end), "HH:mm"), meeting.modelData.where].filter(Boolean).join(", ")
                                        color: Theme.dim; font.pixelSize: 13
                                    }
                                }
                                Rectangle {
                                    id: join
                                    visible: meeting.modelData.link !== "" && !meeting.over
                                    anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                    width: 58; height: 32; radius: 10
                                    color: meeting.going ? Theme.copper : enter.containsMouse ? "#8a4c26" : Theme.on
                                    Label { anchors.centerIn: parent; text: "Join"; font.pixelSize: 14; font.weight: Font.Medium; color: meeting.going ? "#1b1613" : Theme.glyph }
                                    MouseArea { id: enter; anchors.fill: parent; hoverEnabled: true; onClicked: Day.open(meeting.modelData.link) }
                                }
                            }
                        }
                    }
                }

                Item { width: 1; height: 6 }

                Heading { visible: inbox.connected; text: "Unread mail"; note: Day.unread > Day.mails.length ? "newest " + Day.mails.length + " of " + Day.unread : "" }
                Label { visible: inbox.connected && !Day.mails.length; height: 40; verticalAlignment: Text.AlignVCenter; leftPadding: 12; text: Day.mailState === "offline" ? "No connection" : "All read"; color: Theme.dim }
                Flickable {
                    id: letters
                    visible: inbox.connected && Day.mails.length > 0
                    width: parent.width
                    height: Day.mails.length <= 3 ? contentHeight : Math.max(3.5 * 54, calendar.height - y)
                    contentHeight: letterRows.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    SmoothWheel { list: letters; step: 80 }
                    Column {
                        id: letterRows
                        width: parent.width
                        Repeater {
                            model: Day.mails
                            Rectangle {
                                id: letter
                                required property var modelData
                                width: letterRows.width; height: 54; radius: 12
                                color: read.containsMouse ? Theme.hover : "transparent"
                                Label { id: from; x: 12; y: 7; width: parent.width - 24 - when.width - 10; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft; text: letter.modelData.from; font.pixelSize: 15; font.weight: Font.Medium }
                                Label { x: 12; y: 28; width: parent.width - 24; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft; text: letter.modelData.subject; font.pixelSize: 14; color: Theme.dim }
                                Label {
                                    id: when
                                    readonly property date at: new Date(letter.modelData.time)
                                    anchors { right: parent.right; rightMargin: 12; baseline: from.baseline }
                                    text: Day.same(at, Day.now) ? Qt.formatTime(at, "HH:mm") : Day.english.toString(at, "d MMM")
                                    font.pixelSize: 13; color: Theme.dim
                                }
                                MouseArea { id: read; anchors.fill: parent; hoverEnabled: true; onClicked: Day.open(letter.modelData.url) }
                            }
                        }
                    }
                }

                // Until an account is there, or when Google wants a new sign-in.
                Rectangle {
                    visible: !inbox.connected && Day.mailState !== ""
                    width: parent.width; height: ask.implicitHeight + 36; radius: 16
                    color: "#10f7dcc0"
                    Column {
                        id: ask
                        x: 18; y: 18; width: parent.width - 36
                        spacing: 14
                        Label {
                            width: parent.width; wrapMode: Text.Wrap; lineHeight: 1.15
                            text: Day.mailState === "none" ? "Sign in to Google to see your meetings and unread mail here."
                                : Day.mailState === "again" ? "Google wants you to sign in again for " + Day.address + "."
                                : "Google did not let this computer read the mail of " + Day.address + "."
                        }
                        Rectangle {
                            width: words.implicitWidth + 36; height: 40; radius: 12
                            color: sign.containsMouse ? "#ea8f54" : Theme.copper
                            Label { id: words; anchors.centerIn: parent; text: Day.mailState === "refused" ? "Open account settings" : "Sign in to Google"; color: "#1b1613"; font.weight: Font.DemiBold }
                            MouseArea { id: sign; anchors.fill: parent; hoverEnabled: true; onClicked: Day.connectGoogle() }
                        }
                    }
                }
            }
        }
    }

    component Label: Text {
        color: Theme.ink
        textFormat: Text.PlainText
        font { family: Theme.font; pixelSize: 15; features: ({ "tnum": 1 }) }
    }
    component Heading: Item {
        property alias text: title.text
        property string note
        property string brief                   // instead of the note, when there is no room for it
        property alias second: other.text       // after a copper dot
        width: parent.width; height: 32
        Label { id: title; x: 12; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 17; font.weight: Font.Medium }
        TextMetrics { id: full; font: extra.font; text: extra.parent.note }
        Label { id: extra; text: parent.brief && title.implicitWidth + full.width + other.implicitWidth + 63 > parent.width ? parent.brief : parent.note; anchors { right: other.text ? dot.left : parent.right; rightMargin: other.text ? 9 : 12; baseline: title.baseline } font.pixelSize: 14; color: Theme.dim }
        Rectangle { id: dot; visible: other.text !== ""; anchors { right: other.left; rightMargin: 9; verticalCenter: other.verticalCenter; verticalCenterOffset: 1 } width: 5; height: 5; radius: 2.5; color: Theme.copper }
        Label { id: other; anchors { right: parent.right; rightMargin: 12; baseline: title.baseline } font.pixelSize: 14; color: Theme.dim }
    }
    component Push: Rectangle {
        id: push
        property alias icon: sign.name
        property string label
        signal clicked
        width: 34; height: 32; radius: 10
        color: hit.containsMouse ? Theme.hover : "transparent"
        Accessible.role: Accessible.Button
        Accessible.name: label
        Icon { id: sign; anchors.centerIn: parent; size: 20 }
        MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; onClicked: push.clicked() }
    }
}
