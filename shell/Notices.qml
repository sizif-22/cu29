import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// Where messages come from: apps, screenshots, new mail and the next prayer. The island shows them.
Scope {
    id: root
    // Letters for a person: Mona Adel is MA. One letter where letters join, as in Arabic.
    function initials(name) {
        const w = name.replace(/[^\p{L}\p{N}\s]/gu, " ").trim().split(/\s+/).filter(Boolean);
        if (!w.length) return "";
        const a = [...w[0]][0].toUpperCase();
        return w.length > 1 && /^[A-Z\u00C0-\u024F]$/.test(a) ? a + [...w[w.length - 1]][0].toUpperCase() : a;
    }
    // The same person keeps the same shade.
    readonly property var shades: ["#7a4121", "#8a5a2c", "#5f3a2c", "#94522a", "#6b4a3a"]
    function tint(name) { let n = 0; for (const c of name) n = (n * 31 + c.codePointAt(0)) % 9973; return shades[n % shades.length]; }

    NotificationServer {
        bodySupported: true
        actionsSupported: true
        imageSupported: true
        onNotification: n => {
            // Screenshots get their own message below, with a preview that opens the file.
            if (n.appName === "niri") return;
            if (!Quiet.lets(n.desktopEntry || n.appName)) return;
            n.tracked = true;
            const parts = () => ({ title: n.summary || n.appName, body: n.body, image: n.image || (/^(\/|file:)/.test(n.appIcon) ? n.appIcon.replace(/^\//, "file:///") : n.appIcon ? Quickshell.iconPath(n.appIcon, true) : "") });
            const key = Island.push(Object.assign(parts(), {
                glyph: "bell",
                note: n.summary && n.appName && n.appName !== "notify-send" ? n.appName : "now",
                buttons: n.actions.filter(a => a.text).map(a => ({ text: a.identifier === "default" ? "Open" : a.text, run: () => a.invoke() })).slice(0, 3),
                // Urgent ones stay until they are closed.
                stays: n.urgency === NotificationUrgency.Critical,
                seconds: n.expireTimeout > 0 ? Math.max(3, Math.min(20, n.expireTimeout / 1000)) : 6,
                sound: n.hints?.["suppress-sound"] || n.urgency === NotificationUrgency.Low ? "" : "message",
                open: () => { const main = n.actions.find(a => a.identifier === "default"); if (main) main.invoke(); else n.dismiss(); },
                close: () => n.dismiss(),
                expired: () => n.expire()
            }));
            const again = () => Island.change(key, parts());
            n.summaryChanged.connect(again);
            n.bodyChanged.connect(again);
            n.closed.connect(() => Island.drop(key));
        }
    }
    Connections {
        target: Niri
        function onScreenshot(path) {
            Island.push({
                title: "Screenshot saved", body: path ? "Copied too. Click to open." : "Copied, ready to paste.",
                glyph: "camera", note: "now", image: path ? "file://" + path : "", cover: true, seconds: 5,
                open: () => { if (path) Quickshell.execDetached(["xdg-open", path]); }
            });
        }
    }
    Connections {
        target: Day
        function onWrote(mails) {
            if (mails.length > 3) Island.push({ title: mails.length + " new emails", body: "From " + [...new Set(mails.map(m => m.from))].join(", "), glyph: "mail", note: "now", initials: String(mails.length), seconds: 7, sound: "message", open: () => Day.open("https://mail.google.com/mail/?authuser=" + encodeURIComponent(Day.address)) });
            else for (const m of mails.slice().reverse()) Island.push({ title: m.from, body: m.subject, note: "now", glyph: "mail", initials: root.initials(m.from), tint: root.tint(m.from), seconds: 7, sound: "message", open: () => Day.open(m.url), buttons: [{ text: "Open email", run: () => Day.open(m.url) }, { text: "Dismiss", run: () => {} }] });
        }
        // Shown for a moment; the bar keeps it (Day.near).
        function onPrayerSoon(name, time) {
            console.info("Prayer soon:", name, time);
            Island.push({ title: name, body: "Prayer at " + time, minutes: String(Day.nextPrayer.left), glyph: "mosque", seconds: 8, prayer: true, sound: "prayer" });
        }
        function onPrayerNow(name, time) {
            console.info("Prayer now:", name, time);
            Island.push({ title: name + " now", body: "Prayer time, " + time, note: "now", glyph: "mosque", seconds: 20, prayer: true, sound: "prayer" });
        }
    }
    Connections {
        target: Power
        property int warning: 0
        function tell(m) { Island.drop(warning); return Island.push(Object.assign({ minutes: String(Power.percent), unit: "%" }, m)); }
        function onPluggedIn() { warning = tell({ title: "Charging", body: Power.until() || "The charger is in", glyph: "bolt", seconds: 3.5, sound: "plug" }); }
        function onPluggedOut() { warning = tell({ title: "On battery", body: "The charger is out", glyph: "unplug", seconds: 3.5, sound: "unplug" }); }
        function onGettingLow() { warning = tell({ title: "Battery low", body: "Plug in the charger soon", glyph: "batteryLow", tint: "#9c3d1c", seconds: 10, sound: "low" }); }
        function onNearlyEmpty() { warning = tell({ title: "Battery nearly empty", body: "Plug in the charger now", glyph: "batteryLow", tint: "#b8401a", stays: true, sound: "low" }); }
    }
}
