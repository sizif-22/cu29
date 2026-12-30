pragma Singleton
// CPU, GPU, memory, swap, network and temperature. No root, no helper programs.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property real cpu: 0        // 0..1
    property real gpu: 0        // 0..1, Intel graphics only
    property real memory: 0     // 0..1
    property real memoryGb: 0
    property real swap: 0       // 0..1
    property real swapGb: 0
    property real network: 0    // bytes per second, down plus up
    property real temperature: 0
    property bool gpuKnown: false

    readonly property bool cpuTrouble: cpuBusy >= 15 || temperature >= 90
    readonly property bool gpuTrouble: gpuBusy >= 15
    readonly property bool memoryTrouble: memory >= 0.85
    readonly property bool swapTrouble: swap >= 0.5

    // Consecutive 2 second samples above 90%: 15 of them make 30 seconds.
    property int cpuBusy: 0
    property int gpuBusy: 0
    property var last: ({})

    function clamp(x) { return Math.max(0, Math.min(1, x)); }

    function rate(bytes) {
        if (bytes >= 1e6) return (bytes / 1e6).toFixed(1) + " MB/s";
        return Math.round(bytes / 1e3) + " KB/s";
    }

    function readCpu(text) {
        const v = text.slice(0, text.indexOf("\n")).trim().split(/\s+/).slice(1, 9).map(Number);
        const total = v.reduce((a, b) => a + b, 0), idle = v[3] + v[4];
        if (last.total !== undefined && total > last.total)
            cpu = clamp(1 - (idle - last.idle) / (total - last.total));
        last.total = total; last.idle = idle;
        cpuBusy = cpu >= 0.9 ? cpuBusy + 1 : 0;
    }

    function readGpu(text) {
        const idle = Number(text), now = Date.now();
        if (last.gpuAt !== undefined && now > last.gpuAt && now - last.gpuAt < 10000) {
            gpu = clamp(1 - (idle - last.gpuIdle) / (now - last.gpuAt));
            gpuKnown = true;
        }
        last.gpuIdle = idle; last.gpuAt = now;
        gpuBusy = gpu >= 0.9 ? gpuBusy + 1 : 0;
    }

    function readMemory(text) {
        const kb = key => Number((text.match(new RegExp("^" + key + ":\\s+(\\d+)", "m")) ?? [0, 0])[1]);
        const total = kb("MemTotal"), used = total - kb("MemAvailable");
        const swapTotal = kb("SwapTotal"), swapUsed = swapTotal - kb("SwapFree");
        memory = total ? used / total : 0; memoryGb = used / 1048576;
        swap = swapTotal ? swapUsed / swapTotal : 0; swapGb = swapUsed / 1048576;
    }

    function readNetwork(text) {
        // Physical interfaces only, so VPN and container traffic is not counted twice.
        let bytes = 0;
        for (const line of text.split("\n")) {
            const m = line.match(/^\s*(wl|en|ww)\S*:\s*(.*)$/);
            if (m) { const f = m[2].trim().split(/\s+/); bytes += Number(f[0]) + Number(f[8]); }
        }
        const now = Date.now();
        if (last.netAt !== undefined && now > last.netAt)
            network = Math.max(0, (bytes - last.net) * 1000 / (now - last.netAt));
        last.net = bytes; last.netAt = now;
    }

    function readTemperature(text) {
        const t = Number(text) / 1000;
        temperature = temperature ? temperature * 0.7 + t * 0.3 : t;
    }

    FileView { id: statFile; path: "/proc/stat"; onLoaded: root.readCpu(text()) }
    FileView { id: memFile; path: "/proc/meminfo"; onLoaded: root.readMemory(text()) }
    FileView { id: netFile; path: "/proc/net/dev"; onLoaded: root.readNetwork(text()) }
    FileView { id: gpuFile; onLoaded: root.readGpu(text()) }
    FileView { id: tempFile; onLoaded: root.readTemperature(text()) }

    // These two paths can change number between boots, so find them once at start.
    Process {
        running: true
        command: ["sh", "-c", "ls /sys/class/drm/card*/gt/gt0/rc6_residency_ms 2>/dev/null | head -1 | sed 's/^/gpu /'; for h in /sys/class/hwmon/hwmon*; do [ \"$(cat $h/name)\" = coretemp ] && echo \"temp $h/temp1_input\"; done"]
        stdout: SplitParser {
            onRead: line => {
                const [kind, path] = line.split(" ");
                if (kind === "gpu") gpuFile.path = path;
                if (kind === "temp") tempFile.path = path;
            }
        }
    }

    Timer {
        interval: 2000; running: true; repeat: true
        onTriggered: {
            statFile.reload(); memFile.reload(); netFile.reload();
            if (gpuFile.path) gpuFile.reload();
            if (tempFile.path) tempFile.reload();
        }
    }

    // Lets us check the numbers from a terminal: qs ipc call readings dump
    IpcHandler {
        target: "readings"
        function dump(): string {
            return `cpu=${Math.round(root.cpu*100)} gpu=${Math.round(root.gpu*100)} mem=${root.memoryGb.toFixed(1)} memPct=${Math.round(root.memory*100)} swap=${root.swapGb.toFixed(1)} net=${Math.round(root.network/1000)} temp=${root.temperature.toFixed(0)}`;
        }
    }
}
