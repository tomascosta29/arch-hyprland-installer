pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property string cpu: "…"
    property string gpu: "…"
    property string memUsed: "…"
    property string memTotal: "…"
    property string cpuTemp: "…"
    property string gpuTemp: "…"
    property string vramUsed: "…"
    property string vramTotal: "…"
    property string gpuPower: ""
    property string gpuFan: ""
    property string loadAvg: ""
    property int swapUsedGib: 0
    property int swapTotalGib: 0
    property string weather: ""
    property string weatherCondition: ""
    property string weatherSunrise: ""
    property string weatherSunset: ""
    property int diskFreeGib: 0
    property int diskTotalGib: 0
    property real zramUsedBytes: 0
    property int uptimeSeconds: 0
    property string connectivity: "checking"
    property string networkInterface: ""
    property int latencyMs: 0
    property int updates: 0
    property string updateState: "checking"
    property real previousCpuTotal: -1
    property real previousCpuIdle: -1
    property var procStartedAt: ({})
    property int watchdogTick: 0

    // Generous per-collector timeouts: each is well above its cadence. If a
    // collector hangs (stuck /sys read, mounted-volume df, update check), force
    // its Process down so the next scheduled restart() can bring it back. This
    // prevents a single hung subprocess from freezing the bar metrics forever.
    readonly property int systemTimeoutMs: 30000
    readonly property int statusTimeoutMs: 90000
    readonly property int weatherTimeoutMs: 90000
    readonly property int packageTimeoutMs: 120000

    function restart(proc) {
        if (proc.running)
            return;
        proc.running = true;
    }

    function killIfStale(proc, id, timeoutMs) {
        const started = root.procStartedAt[id] || 0;
        if (proc.running && started > 0 && Date.now() - started > timeoutMs) {
            console.warn("Telemetry collector timed out; restarting:", id);
            // running=false terminates the subprocess; the next restart() re-arms it.
            proc.running = false;
        }
    }

    function refreshAll() {
        root.restart(systemProc);
        root.restart(statusProc);
        root.restart(packageProc);
        root.restart(weatherProc);
        Observatory.refresh();
    }

    function updateSystem(payload) {
        try {
            const sample = JSON.parse(payload.trim());
            const total = Number(sample.total);
            const idle = Number(sample.idle);

            if (Number.isFinite(total) && Number.isFinite(idle) && root.previousCpuTotal >= 0) {
                const totalDelta = total - root.previousCpuTotal;
                const idleDelta = idle - root.previousCpuIdle;
                if (totalDelta > 0) {
                    const usage = 100 * (totalDelta - idleDelta) / totalDelta;
                    root.cpu = Math.round(Math.max(0, Math.min(100, usage))) + "%";
                }
            }

            if (Number.isFinite(total) && Number.isFinite(idle)) {
                root.previousCpuTotal = total;
                root.previousCpuIdle = idle;
            }
            root.memUsed = sample.mem_used || "—";
            root.memTotal = sample.mem_total || "—";
            root.gpu = sample.gpu || "—";
            root.cpuTemp = sample.cpu_temp || "—";
            root.gpuTemp = sample.gpu_temp || "—";
            root.vramUsed = sample.vram_used || "—";
            root.vramTotal = sample.vram_total || "—";
            root.gpuPower = sample.gpu_power || "";
            root.gpuFan = sample.gpu_fan || "";
            root.loadAvg = sample.load_avg || "";
            root.swapUsedGib = Number(sample.swap_used) || 0;
            root.swapTotalGib = Number(sample.swap_total) || 0;
        } catch (error) {
            console.warn("System telemetry parse failed:", error);
        }
    }

    function updateStatus(payload) {
        try {
            const sample = JSON.parse(payload.trim());
            root.diskFreeGib = Number(sample.disk_free_gib) || 0;
            root.diskTotalGib = Number(sample.disk_total_gib) || 0;
            root.zramUsedBytes = Number(sample.zram_used_bytes) || 0;
            root.connectivity = sample.connectivity || "checking";
            root.networkInterface = sample.interface || "";
            root.latencyMs = Number(sample.latency_ms) || 0;
            root.uptimeSeconds = Number(sample.uptime_seconds) || 0;
        } catch (error) {
            console.warn("Status telemetry parse failed:", error);
        }
    }

    function updateWeather(payload) {
        const text = (payload || "").trim();
        if (!text) {
            root.weather = "";
            root.weatherCondition = "";
            root.weatherSunrise = "";
            root.weatherSunset = "";
            return;
        }

        try {
            const sample = JSON.parse(text);
            root.weather = sample.temp || "";
            root.weatherCondition = sample.condition || "";
            root.weatherSunrise = root.trimClock(sample.sunrise || "");
            root.weatherSunset = root.trimClock(sample.sunset || "");
        } catch (error) {
            // Legacy plain-temp fallback if an older weather script is still deployed.
            root.weather = text;
            root.weatherCondition = "";
            root.weatherSunrise = "";
            root.weatherSunset = "";
        }
    }

    function trimClock(value) {
        const text = String(value || "").trim();
        if (text.length >= 5 && text[2] === ":")
            return text.slice(0, 5);
        return text;
    }

    function updatePackages(payload) {
        try {
            const sample = JSON.parse(payload.trim());
            root.updateState = sample.class || "error";
            const count = Number.parseInt(sample.text || "0", 10);
            root.updates = Number.isFinite(count) ? count : 0;
        } catch (error) {
            root.updateState = "error";
            console.warn("Package telemetry parse failed:", error);
        }
    }

    Process {
        id: systemProc

        command: ["bash", Quickshell.env("HOME") + "/.config/quickshell/costa/scripts/telemetry", "system"]
        running: true
        onStarted: root.procStartedAt["system"] = Date.now()
        stdout: StdioCollector {
            onStreamFinished: root.updateSystem(text)
        }
    }

    Process {
        id: weatherProc

        command: ["bash", Quickshell.env("HOME") + "/.config/quickshell/costa/scripts/weather"]
        running: true
        onStarted: root.procStartedAt["weather"] = Date.now()
        stdout: StdioCollector {
            onStreamFinished: root.updateWeather(text)
        }
    }

    Process {
        id: statusProc

        command: ["bash", Quickshell.env("HOME") + "/.config/quickshell/costa/scripts/telemetry", "status"]
        running: true
        onStarted: root.procStartedAt["status"] = Date.now()
        stdout: StdioCollector {
            onStreamFinished: root.updateStatus(text)
        }
    }

    Process {
        id: packageProc

        command: [Quickshell.env("HOME") + "/.config/scripts/check_updates"]
        running: true
        onStarted: root.procStartedAt["package"] = Date.now()
        stdout: StdioCollector {
            onStreamFinished: root.updatePackages(text)
        }
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: {
            root.watchdogTick++;
            root.killIfStale(systemProc, "system", root.systemTimeoutMs);
            root.killIfStale(statusProc, "status", root.statusTimeoutMs);
            root.killIfStale(weatherProc, "weather", root.weatherTimeoutMs);
            root.killIfStale(packageProc, "package", root.packageTimeoutMs);
            root.restart(systemProc);
        }
    }

    Timer {
        interval: 1800000
        running: true
        repeat: true
        onTriggered: root.restart(weatherProc)
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: root.restart(statusProc)
    }

    Timer {
        interval: 1800000
        running: true
        repeat: true
        onTriggered: root.restart(packageProc)
    }
}
