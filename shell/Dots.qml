import QtQuick

// Text drawn as a matrix of round dots, 5 by 7 per character.
Item {
    id: root
    property string text
    property color color: Theme.ice
    property real pitch: 9.35
    readonly property var font: ({
        "0": "01110100011001110101110011000101110",
        "1": "00100011000010000100001000010001110",
        "2": "01110100010000100010001000100011111",
        "3": "11111000100010000010000011000101110",
        "4": "00010001100101010010111110001000010",
        "5": "11111100001111000001000011000101110",
        "6": "00110010001000011110100011000101110",
        "7": "11111000010001000100010000100001000",
        "8": "01110100011000101110100011000101110",
        "9": "01110100011000101111000010001001100",
        "T": "11111001000010000100001000010000100",
        "U": "10001100011000110001100011000101110",
        "E": "11111100001000011110100001000011111",
        "M": "10001110111010110101100011000110001",
        "O": "01110100011000110001100011000101110",
        "N": "10001100011100110101100111000110001",
        "W": "10001100011000110101101011010101010",
        "D": "11110100011000110001100011000111110",
        "H": "10001100011000111111100011000110001",
        "F": "11111100001000011110100001000010000",
        "R": "11110100011000111110101001001010001",
        "I": "01110001000010000100001000010001110",
        "S": "01111100001000001110000010000111110",
        "A": "01110100011000111111100011000110001",
    })
    readonly property var layout: {
        const out = [];
        let x = 0;
        for (const ch of text) {
            if (ch === ":") { out.push([x, 2], [x, 4]); x += 2; continue; }
            const bits = font[ch] ?? "";
            for (let i = 0; i < bits.length; i++) if (bits[i] === "1") out.push([x + i % 5, Math.floor(i / 5)]);
            x += 6;
        }
        return { dots: out, columns: x - 1 };
    }
    implicitWidth: layout.columns * pitch
    implicitHeight: 7 * pitch
    Accessible.role: Accessible.StaticText
    Accessible.name: text

    Repeater {
        model: root.layout.dots
        Rectangle {
            required property var modelData
            width: root.pitch * 0.8; height: width; radius: width / 2
            x: modelData[0] * root.pitch + root.pitch * 0.1
            y: modelData[1] * root.pitch + root.pitch * 0.1
            color: root.color
        }
    }
}
