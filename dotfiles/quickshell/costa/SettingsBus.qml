pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property var scripts: Quickshell.env("HOME") + "/.config/scripts"
    readonly property int notifHistoryLimit: 8

    property bool active: false
    property bool dnd: false
    property bool nightLight: false
    property real brightness: 50
    property bool brightnessDragging: false
    property string monitorBrightnessDragging: ""
    property var brightnessMonitors: []
    property int notifDisplayed: 0
    property int notifHistoryCount: 0
    property var notifHistory: []

    // Brightness write coalescing. Dragging a slider fires value-changed every
    // mouse-move; spawning costa-brightness per move would enqueue dozens-hundreds
    // of subprocesses per drag with completion order unguaranteed. Only the
    // nominal "main" brightness ("" connector) is coalesced here; per-monitor
    // writes share the same single-shot timer so a settled final value always
    // lands, while intermediate moves never spawn.
    property real lastBrightWrite: 0
    property real pendingBrightValue: -1
    property string pendingBrightConnector: ""

    readonly property int brightWriteIntervalMs: 90

    function writeBrightnessNow(value, connector) {
        root.lastBrightWrite = Date.now();
        root.pendingBrightValue = -1;
        root.pendingBrightConnector = "";
        if (connector) {
            Quickshell.execDetached([
                root.scripts + "/costa-brightness",
                "set-monitor",
                connector,
                String(value),
            ]);
        } else {
            Quickshell.execDetached([root.scripts + "/costa-brightness", value + "%"]);
        }
    }

    Timer {
        id: brightWriteTimer

        interval: root.brightWriteIntervalMs
        onTriggered: {
            if (root.pendingBrightValue < 0)
                return;
            // Keep the last requested value, coalescing a continuous drag into
            // at most one spawn per interval, then a final trailing-edge write.
            root.writeBrightnessNow(root.pendingBrightValue, root.pendingBrightConnector);
        }
    }

    function refreshState() {
        dndProc.running = true;
        brightnessProc.running = true;
        monitorsJsonProc.running = true;
        notifCountProc.running = true;
        notifHistoryCountProc.running = true;
        notifHistoryProc.running = true;
        nightLightProc.running = true;
    }

    function parseDunstVariant(value) {
        if (value && typeof value === "object" && Object.prototype.hasOwnProperty.call(value, "data"))
            return value.data;
        return value;
    }

    function parseNotifHistory(text) {
        try {
            const payload = JSON.parse(text.trim());
            const entries = Array.isArray(payload?.data?.[0]) ? payload.data[0] : [];
            const items = [];
            for (let index = 0; index < entries.length && items.length < root.notifHistoryLimit; index++) {
                const entry = entries[index];
                if (!entry)
                    continue;
                const id = Number(root.parseDunstVariant(entry.id));
                if (!Number.isFinite(id))
                    continue;
                const summary = String(root.parseDunstVariant(entry.summary) || "").trim();
                const body = String(root.parseDunstVariant(entry.body) || "").trim();
                const appname = String(root.parseDunstVariant(entry.appname) || "").trim();
                items.push({
                    id: id,
                    appname: appname || "Notification",
                    summary: summary || body || "Notification",
                    body: body,
                });
            }
            return items;
        } catch (error) {
            return root.notifHistory;
        }
    }

    function popNotification(id) {
        if (!Number.isFinite(id))
            return;
        Quickshell.execDetached(["dunstctl", "history-pop", String(id)]);
        root.refreshState();
    }

    function removeNotification(id) {
        if (!Number.isFinite(id))
            return;
        Quickshell.execDetached(["dunstctl", "history-rm", String(id)]);
        root.refreshState();
    }

    function clearNotificationHistory() {
        Quickshell.execDetached(["dunstctl", "history-clear"]);
        root.notifHistory = [];
        root.notifHistoryCount = 0;
        root.refreshState();
    }

    function closeAllNotifications() {
        Quickshell.execDetached(["dunstctl", "close-all"]);
        root.refreshState();
    }

    function monitorDisplayLabel(monitor) {
        if (!monitor)
            return "Display";
        const hyprlandMonitors = Hyprland.monitors.values;
        for (let index = 0; index < hyprlandMonitors.length; index++) {
            const entry = hyprlandMonitors[index];
            if (entry.name === monitor.connector)
                return entry.description || monitor.label || monitor.connector;
        }
        return monitor.label || monitor.connector;
    }

    function setBrightness(percent) {
        const value = Math.round(Math.max(0, Math.min(100, percent)));
        // Update live UI state immediately, coalesce the actual backlight write.
        root.brightness = value;
        const monitors = root.brightnessMonitors.slice();
        for (let index = 0; index < monitors.length; index++)
            monitors[index] = Object.assign({}, monitors[index], { brightness: value });
        root.brightnessMonitors = monitors;
        root.pendingBrightValue = value;
        root.pendingBrightConnector = "";
        brightWriteTimer.restart();
        if (!root.brightnessDragging)
            StageBus.queueBrightness(value);
    }

    function setMonitorBrightness(connector, percent) {
        const value = Math.round(Math.max(0, Math.min(100, percent)));
        const monitors = root.brightnessMonitors.slice();
        for (let index = 0; index < monitors.length; index++) {
            if (monitors[index].connector === connector) {
                monitors[index] = Object.assign({}, monitors[index], { brightness: value });
                break;
            }
        }
        root.brightnessMonitors = monitors;
        root.pendingBrightValue = value;
        root.pendingBrightConnector = connector;
        brightWriteTimer.restart();
        if (!root.brightnessDragging && root.monitorBrightnessDragging.length === 0) {
            let sum = 0;
            for (let index = 0; index < monitors.length; index++)
                sum += monitors[index].brightness;
            root.brightness = monitors.length > 0 ? sum / monitors.length : value;
            StageBus.queueBrightness(value);
        }
    }

    function toggleNightLight() {
        const next = !root.nightLight;
        Quickshell.execDetached([
            "hyprctl",
            "hyprsunset",
            "temperature",
            next ? "4500" : "6500",
        ]);
        root.nightLight = next;
    }

    function toggleDnd() {
        const next = !root.dnd;
        Quickshell.execDetached(["dunstctl", "set-paused", next ? "true" : "false"]);
        root.dnd = next;
    }

    Process {
        id: dndProc

        command: ["dunstctl", "is-paused"]
        stdout: StdioCollector {
            onStreamFinished: root.dnd = text.trim() === "true"
        }
    }

    Process {
        id: notifCountProc

        command: ["dunstctl", "count", "displayed"]
        stdout: StdioCollector {
            onStreamFinished: {
                const value = Number(text.trim());
                root.notifDisplayed = Number.isFinite(value) ? value : 0;
            }
        }
    }

    Process {
        id: notifHistoryCountProc

        command: ["dunstctl", "count", "history"]
        stdout: StdioCollector {
            onStreamFinished: {
                const value = Number(text.trim());
                root.notifHistoryCount = Number.isFinite(value) ? value : 0;
            }
        }
    }

    Process {
        id: notifHistoryProc

        command: ["dunstctl", "history"]
        stdout: StdioCollector {
            onStreamFinished: root.notifHistory = root.parseNotifHistory(text)
        }
    }

    Process {
        id: brightnessProc

        command: [root.scripts + "/costa-brightness", "--machine-readable"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.brightnessDragging || root.monitorBrightnessDragging.length > 0)
                    return;
                const parts = text.trim().split(",");
                let value = Number(parts[2]);
                if (!Number.isFinite(value))
                    value = Number(String(parts[3] || "").replace("%", ""));
                if (Number.isFinite(value))
                    root.brightness = value;
            }
        }
    }

    Process {
        id: monitorsJsonProc

        command: [root.scripts + "/costa-brightness", "monitors-json"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.monitorBrightnessDragging.length > 0)
                    return;
                try {
                    const monitors = JSON.parse(text.trim());
                    if (!Array.isArray(monitors))
                        return;
                    root.brightnessMonitors = monitors;
                    if (!root.brightnessDragging && monitors.length > 0) {
                        let sum = 0;
                        for (let index = 0; index < monitors.length; index++)
                            sum += Number(monitors[index].brightness) || 0;
                        root.brightness = sum / monitors.length;
                    }
                } catch (error) {
                }
            }
        }
    }

    Process {
        id: nightLightProc

        command: ["hyprctl", "hyprsunset", "temperature"]
        stdout: StdioCollector {
            onStreamFinished: {
                const value = Number(text.trim());
                root.nightLight = Number.isFinite(value) && value < 6000;
            }
        }
    }

    Timer {
        interval: 2000
        running: root.active
        repeat: true
        onTriggered: root.refreshState()
    }
}
