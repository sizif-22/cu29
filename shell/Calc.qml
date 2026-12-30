pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The calculator behind CalcPanel.qml. Super + C opens and closes it.
Singleton {
    id: root
    property string on: ""                      // the screen that shows it, or empty
    property point place: Qt.point(-1, -1)      // where it was dragged to
    property string text: ""
    property bool fresh: false                  // the text is a result: a digit starts anew
    property bool wrong: false
    property var tape: []                       // earlier sums, newest first: { sum, result }
    readonly property var value: solve(text)
    readonly property string result: value === null ? "" : show(value)
    function toggle() { on = on ? "" : Panels.here(); }

    // Numbers, + - × ÷ ^, brackets and %. "200 + 10%" adds a tenth of the 200, as on any calculator. null: not a sum yet.
    function solve(text) {
        const parts = text.replace(/\s|,/g, "").match(/\d+\.?\d*(?:e[+-]?\d+)?|\.\d+|[-+×÷^()%]/g) ?? [];
        if (!parts.length || parts.join("") !== text.replace(/\s|,/g, "")) return null;
        let i = 0;
        const fail = () => { throw 0; };
        let sum, sign;
        const atom = () => {
            const p = parts[i++];
            if (p === "(") { const v = sum(); if (i < parts.length && parts[i++] !== ")") fail(); return v; }     // the last bracket may be missing
            if (p === undefined || !/[\d.]/.test(p[0])) fail();
            return Number(p);
        };
        const post = () => { let v = atom(), percent = false; while (parts[i] === "%") { i++; v /= 100; percent = true; } return { v: v, percent: percent }; };
        const power = () => { const a = post(); if (parts[i] !== "^") return a; i++; return { v: Math.pow(a.v, sign().v), percent: false }; };
        sign = () => { if (parts[i] === "-") { i++; const a = sign(); return { v: -a.v, percent: a.percent }; } if (parts[i] === "+") { i++; return sign(); } return power(); };
        const times = () => {
            let a = sign();
            // Two brackets side by side multiply.
            while (parts[i] === "×" || parts[i] === "÷" || parts[i] === "(") { const op = parts[i]; if (op !== "(") i++; const b = sign(); a = { v: op === "÷" ? a.v / b.v : a.v * b.v, percent: false }; }
            return a;
        };
        sum = () => {
            let a = times().v;
            while (parts[i] === "+" || parts[i] === "-") { const op = parts[i++], b = times(), by = b.percent ? a * b.v : b.v; a = op === "+" ? a + by : a - by; }
            return a;
        };
        try { const v = sum(); return i === parts.length && !isNaN(v) ? v : null; } catch (e) { return null; }
    }
    function show(v) {
        if (!isFinite(v)) return "Cannot divide by 0";
        if (v !== 0 && (Math.abs(v) >= 1e15 || Math.abs(v) < 1e-9)) return String(Number(v.toPrecision(10)));
        // 0.1 + 0.2 is 0.3 here.
        const [whole, rest] = String(Number(v.toPrecision(13))).split(".");
        return whole.replace(/\B(?=(\d{3})+$)/g, ",") + (rest ? "." + rest : "");
    }
    function press(key) {
        wrong = false;
        const last = text.slice(-1);
        if (key === "C") { text = ""; fresh = false; return; }
        if (key === "back") { text = fresh ? "" : text.slice(0, -1); fresh = false; return; }
        if (key === "=") {
            if (value === null || !isFinite(value)) { wrong = text !== ""; return; }
            if (/[^\d.,]/.test(text.replace(/^-/, ""))) tape = [{ sum: text, result: result }, ...tape].slice(0, 20);
            text = result.replace(/,/g, ""); fresh = true;
            return;
        }
        if (fresh && /[\d.(]/.test(key)) text = "";
        fresh = false;
        const t = text;
        if (/[+×÷^]/.test(key)) { if (!t || t.slice(-1) === "(") return; text = t.replace(/[-+×÷^]+$/, "") + key; return; }
        if (key === "-") { text = /[-+]$/.test(t) ? t.slice(0, -1) + "-" : t + "-"; return; }
        if (key === "%") { if (/[\d)%]$/.test(t)) text = t + key; return; }
        if (key === ".") { if (/\d*\.\d*$/.test(t)) return; text = t + (/\d$/.test(t) ? "." : "0."); return; }
        if (key === "()") { const open = (t.match(/\(/g) ?? []).length - (t.match(/\)/g) ?? []).length; text = t + (open > 0 && /[\d)%]$/.test(t) ? ")" : /[\d)%]$/.test(t) ? "×(" : "("); return; }
        if (t.length < 80) text = t + key;
    }
    // From the keyboard, also with the Arabic one.
    function type(c) {
        const at = "٠١٢٣٤٥٦٧٨٩".indexOf(c);
        const key = at >= 0 && c ? String(at) : { "*": "×", "x": "×", "/": "÷", ",": ".", "٫": ".", "c": "C", "C": "C", "٪": "%" }[c] ?? c;
        if (!/^([\d.+\-×÷^()%C=])$/.test(key)) return false;
        press(key);
        return true;
    }
    function copy() { if (result && isFinite(value)) Quickshell.execDetached(["wl-copy", "--", result.replace(/,/g, "")]); }

    function keep() { kept.setText(JSON.stringify({ place: [place.x, place.y] })); }
    FileView { id: kept; path: Quickshell.statePath("calc.json"); printErrors: false; blockLoading: true; Component.onCompleted: { try { const p = JSON.parse(text()).place; root.place = Qt.point(p[0], p[1]); } catch (e) {} } }
    IpcHandler { target: "calc"; function toggle(): void { root.toggle(); } function solve(sum: string): string { const v = root.solve(sum); return v === null ? "?" : root.show(v); } }
}
