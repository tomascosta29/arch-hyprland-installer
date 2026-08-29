//@ pragma UseQApplication
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

Scope {
    PersistentProperties {
        id: shellState

        reloadableId: "costaShellState"
        property bool caffeine: false
        property int caffeineUntil: 0
    }

    Timer {
        interval: 15000
        repeat: true
        running: shellState.caffeine && shellState.caffeineUntil > 0
        onTriggered: {
            if (shellState.caffeineUntil > 0 && Math.floor(Date.now() / 1000) >= shellState.caffeineUntil) {
                shellState.caffeine = false;
                shellState.caffeineUntil = 0;
            }
        }
    }

    // Backstop for hypridle suspend / logind idle: Wayland IdleInhibitor covers
    // compositor listeners; this also blocks systemd sleep while caffeine is on.
    Process {
        running: shellState.caffeine
        command: [
            "systemd-inhibit",
            "--what=idle:sleep",
            "--who=Costa",
            "--why=Caffeine keep awake",
            "sleep",
            "infinity",
        ]
    }

    IpcHandler {
        target: "stage"

        function show(title: string, detail: string): void {
            StageBus.push("󰋼", title, detail, -1, Colors.cyan, 2600, 20, "");
        }

        function volume(): void {
            StageBus.revealVolume();
        }

        function media(): void {
            StageBus.revealMedia(true);
        }

        function brightness(): void {
            brightnessToastProc.announce = true;
            brightnessToastProc.running = true;
        }

        function brightnessValue(percent: real): void {
            StageBus.queueBrightness(percent);
        }

        function theme(name: string): void {
            StageBus.revealTheme(name);
        }
    }

    Process {
        id: brightnessToastProc

        property bool announce: false

        command: [
            Quickshell.env("HOME") + "/.config/scripts/costa-brightness",
            "--machine-readable",
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!brightnessToastProc.announce)
                    return;
                brightnessToastProc.announce = false;
                const parts = text.trim().split(",");
                let value = Number(parts[2]);
                if (!Number.isFinite(value))
                    value = Number(String(parts[3] || "").replace("%", ""));
                if (Number.isFinite(value)) {
                    SettingsBus.brightness = value;
                    StageBus.queueBrightness(value);
                }
            }
        }
        // If costa-brightness fails with no output the collector's
        // onStreamFinished never fires; clear the announce flag on exit so a
        // stale `announce=true` cannot leak into the next unrelated invocation.
        onExited: brightnessToastProc.announce = false
    }

    IpcHandler {
        target: "activity"

        function upsert(id: string, title: string, detail: string, progress: real, monitor: string, priority: int): void {
            ActivityBus.upsertExternal(id, title, detail, progress, monitor, priority);
        }

        function complete(id: string, detail: string): void {
            ActivityBus.completeExternal(id, detail);
        }

        function fail(id: string, detail: string): void {
            ActivityBus.failExternal(id, detail);
        }

        function remove(id: string): void {
            ActivityBus.removeExternal(id);
        }

        function clear(): void {
            ActivityBus.clearExternal();
        }

        function count(monitor: string): int {
            return ActivityBus.countForMonitor(monitor);
        }
    }

    IpcHandler {
        target: "power"

        function toggle(): void {
            PowerBus.requestToggle();
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: panel
            required property var modelData
            screen: modelData

            anchors {
                top: true
                left: true
                right: true
            }

            margins {
                top: Colors.barMargin
                left: Colors.barSideMargin
                right: Colors.barSideMargin
            }

            implicitHeight: Colors.barHeight
            exclusiveZone: Colors.barHeight
            color: "transparent"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            Bar {
                anchors.centerIn: parent
                width: parent.width
                height: parent.height
                modelData: panel.modelData
                persistentState: shellState
            }
        }
    }
}
