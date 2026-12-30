pragma Singleton
// Filled marks on a 24 by 24 grid, where Icons.qml is drawn with lines. No logos of apps: those belong to their owners.
// To give an app a mark of its own, add it here and name it in Apps.qml.
// fill: the mark; where parts overlap there is a hole. soft: a fainter second tone behind it.
import QtQuick
import Quickshell

Singleton {
    readonly property var marks: ({
        // seven dots, like an ice crystal
        "launcher": { fill: "M9.1 12A2.9 2.9 0 1 1 14.9 12 2.9 2.9 0 1 1 9.1 12zM16.32 15.85A2.35 2.35 0 1 1 21.02 15.85 2.35 2.35 0 1 1 16.32 15.85zM9.65 19.7A2.35 2.35 0 1 1 14.35 19.7 2.35 2.35 0 1 1 9.65 19.7zM2.98 15.85A2.35 2.35 0 1 1 7.68 15.85 2.35 2.35 0 1 1 2.98 15.85zM2.98 8.15A2.35 2.35 0 1 1 7.68 8.15 2.35 2.35 0 1 1 2.98 8.15zM9.65 4.3A2.35 2.35 0 1 1 14.35 4.3 2.35 2.35 0 1 1 9.65 4.3zM16.32 8.15A2.35 2.35 0 1 1 21.02 8.15 2.35 2.35 0 1 1 16.32 8.15z" },
        // four tiles, one turned
        "launcherTurn": { fill: "M5.2 3L8.4 3A2.2 2.2 0 0 1 10.6 5.2L10.6 8.4A2.2 2.2 0 0 1 8.4 10.6L5.2 10.6A2.2 2.2 0 0 1 3 8.4L3 5.2A2.2 2.2 0 0 1 5.2 3zM5.2 13.4L8.4 13.4A2.2 2.2 0 0 1 10.6 15.6L10.6 18.8A2.2 2.2 0 0 1 8.4 21L5.2 21A2.2 2.2 0 0 1 3 18.8L3 15.6A2.2 2.2 0 0 1 5.2 13.4zM15.6 13.4L18.8 13.4A2.2 2.2 0 0 1 21 15.6L21 18.8A2.2 2.2 0 0 1 18.8 21L15.6 21A2.2 2.2 0 0 1 13.4 18.8L13.4 15.6A2.2 2.2 0 0 1 15.6 13.4zM15.36 3.14Q17.2 1.3 19.04 3.14L20.86 4.96Q22.7 6.8 20.86 8.64L19.04 10.46Q17.2 12.3 15.36 10.46L13.54 8.64Q11.7 6.8 13.54 4.96z" },
        // four petals, two of them faint
        "launcherPetals": { fill: "M11.3 11.3L6.6 11.3A4.3 4.3 0 0 1 2.3 7L2.3 6.6A4.3 4.3 0 0 1 6.6 2.3L7 2.3A4.3 4.3 0 0 1 11.3 6.6zM12.7 12.7L17.4 12.7A4.3 4.3 0 0 1 21.7 17L21.7 17.4A4.3 4.3 0 0 1 17.4 21.7L17 21.7A4.3 4.3 0 0 1 12.7 17.4z", soft: "M12.7 11.3L12.7 6.6A4.3 4.3 0 0 1 17 2.3L17.4 2.3A4.3 4.3 0 0 1 21.7 6.6L21.7 7A4.3 4.3 0 0 1 17.4 11.3zM11.3 12.7L11.3 17.4A4.3 4.3 0 0 1 7 21.7L6.6 21.7A4.3 4.3 0 0 1 2.3 17.4L2.3 17A4.3 4.3 0 0 1 6.6 12.7z" },
    })
}
