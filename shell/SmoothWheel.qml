import QtQuick

// Gliding scroll, the way Lenis does it on websites: the wheel only moves a goal, and on every frame the list
// covers a part of what is left. Fast turns add up, and it always slows down softly.
// A touchpad moves the list directly and glides on after the fingers lift.
// Only the phase tells them apart: Qt calls both "touchpad" and gives both a pixel distance.
WheelHandler {
    id: root
    required property Flickable list
    property real step: 130         // pixels per notch
    property real gain: 1           // how far the list goes for the fingers on a touchpad
    property real pull: 7.5         // how much of the way it covers, per second. Lower glides longer.
    property real target: 0
    property real speed: 0          // of the fingers, in pixels per second
    property real when: 0
    readonly property bool moving: glide.running
    readonly property real first: list.originY
    readonly property real last: list.originY + Math.max(0, list.contentHeight - list.height)
    function within(y) { return Math.max(first, Math.min(last, y)); }
    function stop() { glide.stop(); }
    function to(y) { target = within(y); if (Math.abs(target - list.contentY) > 0.5) glide.start(); }
    acceptedDevices: PointerDevice.AllDevices
    onWheel: e => {
        if (e.phase === Qt.NoScrollPhase) return to((glide.running ? target : list.contentY) - e.angleDelta.y / 120 * step);
        const now = Date.now(), passed = Math.max(4, now - when);
        when = now;
        if (e.phase === Qt.ScrollBegin) { glide.stop(); speed = 0; }
        if (e.phase === Qt.ScrollEnd) { if (passed < 80 && Math.abs(speed) > 60) to(list.contentY + speed / pull); return; }
        glide.stop();
        const by = -e.pixelDelta.y * gain;
        speed = 0.65 * speed + 0.35 * (by * 1000 / passed);
        list.contentY = within(list.contentY + by);
    }
    property FrameAnimation glide: FrameAnimation {
        onTriggered: {
            const goal = root.within(root.target), left = goal - root.list.contentY;
            if (Math.abs(left) < 0.4) { root.list.contentY = goal; stop(); }
            else root.list.contentY += left * (1 - Math.exp(-root.pull * Math.min(0.05, frameTime)));
        }
    }
}
