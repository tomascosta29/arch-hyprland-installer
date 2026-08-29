pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property bool active: false
    property bool loading: false
    property int revision: 0
    property var data: ({})
    property real startedAt: 0
    readonly property int timeoutMs: 15000

    function emptyData() {
        return {
            hostname: "",
            kernel: "",
            cpu_model: "",
            cores: 0,
            load: [0, 0, 0],
            uptime_seconds: 0,
            cpu_mhz: 0,
            cpu_temp_c: 0,
            memory: {},
            zram_used_bytes: 0,
            cpu_cores: [],
            gpu: null,
            sensors: [],
            mounts: [],
            interfaces: [],
            top_cpu: [],
            top_mem: [],
            session: { monitors: [], workspaces: [], focused: null }
        };
    }

    Component.onCompleted: root.data = root.emptyData()

    function refresh() {
        if (dashboardProc.running)
            return;
        root.loading = true;
        dashboardProc.running = true;
    }

    function setActive(value) {
        root.active = value;
        if (value)
            root.refresh();
    }

    function parse(payload) {
        try {
            const sample = JSON.parse(payload.trim());
            root.data = sample;
            root.revision++;
        } catch (error) {
            console.warn("Telemetry dashboard parse failed:", error);
        } finally {
            root.loading = false;
        }
    }

    Process {
        id: dashboardProc

        command: ["bash", Quickshell.env("HOME") + "/.config/quickshell/costa/scripts/telemetry", "dashboard"]
        onStarted: root.startedAt = Date.now()
        stdout: StdioCollector {
            onStreamFinished: root.parse(text)
        }
        onExited: root.loading = false
    }

    Timer {
        interval: 3000
        running: root.active
        repeat: true
        onTriggered: {
            // If the dashboard collector hangs, force it down so the next
            // refresh() re-arms it; otherwise the loading spinner spins forever
            // and the view freezes until shell reload.
            if (dashboardProc.running && root.startedAt > 0 && Date.now() - root.startedAt > root.timeoutMs) {
                console.warn("Telemetry dashboard collector timed out; restarting");
                dashboardProc.running = false;
            }
            root.refresh();
        }
    }
}
