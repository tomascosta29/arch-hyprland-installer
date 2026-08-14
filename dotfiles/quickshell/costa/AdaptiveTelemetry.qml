import QtQuick

Rectangle {
    id: root

    property string screenName: ""

    readonly property real cpuTempValue: Number.parseFloat(Telemetry.cpuTemp || "") || 0
    readonly property real gpuTempValue: Number.parseFloat(Telemetry.gpuTemp || "") || 0
    readonly property real gpuUsageValue: Number.parseFloat(Telemetry.gpu || "") || 0
    readonly property bool showGpuDetail: Profile.telemetryGpu && root.gpuUsageValue >= 20 && (Telemetry.gpuPower !== "" || Telemetry.gpuFan !== "")
    readonly property bool showZram: Telemetry.zramUsedBytes >= 256 * 1024 * 1024
    readonly property bool online: Telemetry.connectivity === "online"

    implicitWidth: telemetryRow.implicitWidth + 22
    implicitHeight: 36
    radius: height / 2
    color: pillMouse.containsMouse
        ? Qt.rgba(Colors.softBlue.r, Colors.softBlue.g, Colors.softBlue.b, 0.22)
        : Qt.rgba(Colors.softBlue.r, Colors.softBlue.g, Colors.softBlue.b, 0.15)

    TelemetryPopup {
        id: telemetryPopup

        anchorItem: root
        screenName: root.screenName
    }

    function weatherText(value) {
        return (value || "—").replace("°C", "°");
    }

    function temperatureColor(value, warm, hot, fallback) {
        if (value >= hot)
            return Colors.red;
        if (value >= warm)
            return Colors.yellow;
        return fallback;
    }

    function connectivityText() {
        switch (Telemetry.connectivity) {
        case "portal":
            return "Sign in";
        case "limited":
            return "No internet";
        case "offline":
            return "Offline";
        default:
            return "Checking";
        }
    }

    function connectivityColor() {
        switch (Telemetry.connectivity) {
        case "online":
            return Colors.cyan;
        case "portal":
            return Colors.yellow;
        case "limited":
            return Colors.red;
        default:
            return Colors.foregroundDim;
        }
    }

    function diskColor() {
        if (Telemetry.diskFreeGib > 0 && Telemetry.diskFreeGib <= 20)
            return Colors.red;
        if (Telemetry.diskFreeGib > 0 && Telemetry.diskFreeGib <= 50)
            return Colors.yellow;
        return Colors.softGreen;
    }

    function updatesColor() {
        if (Telemetry.updateState === "error")
            return Colors.red;
        if (Telemetry.updates >= 50)
            return Colors.yellow;
        if (Telemetry.updates > 0)
            return Colors.accent;
        return Colors.foregroundDim;
    }

    component MetricGroup: Row {
        property color accent: Colors.accent
        property string icon: ""
        spacing: 5

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: icon !== ""
            text: icon
            color: accent
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 15
        }
    }

    component PrimaryValue: Text {
        property color accent: Colors.foreground
        anchors.verticalCenter: parent.verticalCenter
        color: accent
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: 13
        font.weight: Font.DemiBold
    }

    component SecondaryValue: Text {
        property color accent: Colors.foreground
        anchors.verticalCenter: parent.verticalCenter
        color: Qt.rgba(accent.r, accent.g, accent.b, 0.78)
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: 12
        font.weight: Font.Medium
    }

    Row {
        id: telemetryRow

        anchors.centerIn: parent
        spacing: 14

        MetricGroup {
            accent: Colors.cyan
            icon: "󰖐"

            PrimaryValue {
                accent: Colors.cyan
                text: root.weatherText(Telemetry.weather)
            }
        }

        MetricGroup {
            accent: Colors.accent
            icon: "󰻠"

            PrimaryValue {
                accent: Colors.accent
                text: Telemetry.cpu
            }
            SecondaryValue {
                accent: root.temperatureColor(root.cpuTempValue, 75, 85, Colors.accent)
                text: Telemetry.cpuTemp
            }
        }

        MetricGroup {
            accent: Colors.lavender
            icon: "󰍛"

            PrimaryValue {
                accent: Colors.lavender
                text: Telemetry.memUsed + "/" + Telemetry.memTotal
            }
            SecondaryValue {
                visible: root.showZram
                accent: Colors.yellow
                text: "Z " + Format.byteText(Telemetry.zramUsedBytes)
            }
        }

        MetricGroup {
            visible: Profile.telemetryGpu
            accent: Colors.softPeach
            icon: "󰢮"

            PrimaryValue {
                accent: Colors.softPeach
                text: Telemetry.gpu
            }
            SecondaryValue {
                accent: root.temperatureColor(root.gpuTempValue, 80, 90, Colors.softPeach)
                text: Telemetry.gpuTemp
            }
            SecondaryValue {
                accent: Colors.softPeach
                text: Telemetry.vramUsed + "/" + Telemetry.vramTotal
            }
            SecondaryValue {
                visible: root.showGpuDetail && Telemetry.gpuPower !== ""
                accent: Colors.lavender
                text: Telemetry.gpuPower
            }
            SecondaryValue {
                visible: root.showGpuDetail && Telemetry.gpuFan !== ""
                accent: Colors.lavender
                text: Telemetry.gpuFan
            }
        }

        MetricGroup {
            accent: root.diskColor()
            icon: "󰋊"

            PrimaryValue {
                accent: root.diskColor()
                text: Telemetry.diskFreeGib > 0 ? Telemetry.diskFreeGib + "G free" : "—"
            }
        }

        MetricGroup {
            accent: root.connectivityColor()
            icon: ""

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 7
                height: 7
                radius: width / 2
                color: root.connectivityColor()
            }
            PrimaryValue {
                visible: root.online
                accent: Colors.cyan
                text: "↓" + Format.rateText(Observatory.healthy ? Observatory.networkRx : 0)
            }
            PrimaryValue {
                visible: root.online
                accent: Colors.lavender
                text: "↑" + Format.rateText(Observatory.healthy ? Observatory.networkTx : 0)
            }
            PrimaryValue {
                visible: !root.online
                accent: root.connectivityColor()
                text: root.connectivityText()
            }
            SecondaryValue {
                visible: root.online && Telemetry.latencyMs >= 200
                accent: Telemetry.latencyMs >= 500 ? Colors.red : Colors.yellow
                text: Telemetry.latencyMs + "ms"
            }
        }

        MetricGroup {
            accent: root.updatesColor()
            icon: "󰏔"

            PrimaryValue {
                accent: root.updatesColor()
                text: Telemetry.updateState === "error" ? "!" : Telemetry.updates
            }
        }
    }

    MouseArea {
        id: pillMouse

        z: 1
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: telemetryPopup.toggle()
    }
}
