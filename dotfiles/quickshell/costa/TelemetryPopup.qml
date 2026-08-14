import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Controls

PopupWindow {
    id: root

    property Item anchorItem
    property string screenName: ""
    property string activeTab: "overview"

    readonly property var dash: {
        TelemetryDashboard.revision;
        return TelemetryDashboard.data;
    }
    readonly property var gitContext: {
        Observatory.revision;
        return Observatory.contextFor(root.screenName);
    }
    readonly property var monitorActivities: {
        ActivityBus.revision;
        return ActivityBus.activities.filter(item => ActivityBus.matchesMonitor(item, root.screenName));
    }
    readonly property var observatoryTasks: {
        Observatory.revision;
        return Observatory.tasks;
    }
    readonly property bool showGpu: Profile.telemetryGpu && root.dash.gpu
    readonly property var tabs: [
        { id: "overview", label: "Overview", icon: "󰕮" },
        { id: "compute", label: "Compute", icon: "󰻠" },
        { id: "memory", label: "Memory", icon: "󰍛" },
        { id: "storage", label: "Storage", icon: "󰋊" },
        { id: "network", label: "Network", icon: "󰛳" },
        { id: "session", label: "Session", icon: "󰍹" },
    ]

    visible: false
    implicitWidth: 760
    implicitHeight: panel.implicitHeight
    color: "transparent"

    anchor.item: root.anchorItem
    anchor.edges: Edges.Bottom | Edges.Right
    anchor.gravity: Edges.Bottom | Edges.Right
    anchor.margins.top: 8
    anchor.adjustment: PopupAdjustment.FlipY | PopupAdjustment.SlideX | PopupAdjustment.SlideY

    function open() {
        if (!root.anchorItem)
            return;
        root.anchor.updateAnchor();
        root.activeTab = "overview";
        Telemetry.refreshAll();
        Observatory.refresh();
        TelemetryDashboard.setActive(true);
        root.visible = true;
        focusGrab.active = true;
    }

    function close() {
        root.visible = false;
        TelemetryDashboard.setActive(false);
        focusGrab.active = false;
    }

    function toggle() {
        if (root.visible)
            root.close();
        else
            root.open();
    }

    function refresh() {
        Telemetry.refreshAll();
        Observatory.refresh();
        TelemetryDashboard.refresh();
    }

    function formatGiB(kb, digits) {
        return Format.kbToGiB(kb).toFixed(digits === undefined ? 1 : digits) + " GiB";
    }

    function loadText() {
        const load = root.dash.load || [];
        if (load.length < 3)
            return "—";
        return load[0].toFixed(2) + " · " + load[1].toFixed(2) + " · " + load[2].toFixed(2);
    }

    function interfaceStateColor(state) {
        switch (state) {
        case "up":
            return Colors.cyan;
        case "down":
            return Colors.foregroundDim;
        default:
            return Colors.yellow;
        }
    }

    function taskElapsed(seconds) {
        if (seconds < 60)
            return seconds + "s";
        if (seconds < 3600)
            return Math.floor(seconds / 60) + "m";
        return Math.floor(seconds / 3600) + "h " + Math.floor((seconds % 3600) / 60) + "m";
    }

    function avgCoreUsage() {
        const cores = root.dash.cpu_cores || [];
        if (cores.length === 0)
            return 0;
        let sum = 0;
        for (let index = 0; index < cores.length; index++)
            sum += Number(cores[index].usage) || 0;
        return sum / cores.length;
    }

    function memRatio() {
        if (!root.dash.memory || !root.dash.memory.total_kb)
            return 0;
        return root.dash.memory.used_kb / root.dash.memory.total_kb;
    }

    component SectionCard: Rectangle {
        default property alias content: body.data
        width: parent ? parent.width : 400
        radius: 12
        color: Colors.backgroundAlt1
        border.width: 1
        border.color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.06)
        implicitHeight: body.implicitHeight + 24

        Column {
            id: body

            anchors {
                fill: parent
                margins: 12
            }
            spacing: 10
        }
    }

    onVisibleChanged: {
        if (!root.visible) {
            TelemetryDashboard.setActive(false);
            focusGrab.active = false;
        }
    }

    HyprlandFocusGrab {
        id: focusGrab

        windows: [root]

        onCleared: root.visible = false
    }

    Rectangle {
        id: panelShadow

        width: parent.width
        height: panel.implicitHeight
        radius: Colors.pillRadius
        color: "#000000"
        opacity: 0.24
        anchors.top: panel.top
        anchors.topMargin: 6
        anchors.horizontalCenter: panel.horizontalCenter
    }

    Rectangle {
        id: panel

        width: parent.width
        implicitHeight: bodyColumn.implicitHeight + 28
        radius: Colors.pillRadius
        color: Qt.rgba(Colors.background.r, Colors.background.g, Colors.background.b, 0.97)
        border.width: 1
        border.color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.08)

        Rectangle {
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                leftMargin: Colors.pillRadius
                rightMargin: Colors.pillRadius
            }
            height: 1
            color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.06)
        }

        Column {
            id: bodyColumn

            anchors {
                fill: parent
                margins: 14
            }
            spacing: 12

            TelemetryPopupHeader {
                popup: root
            }

            Row {
                width: parent.width
                spacing: 6

                Repeater {
                    model: root.tabs

                    Item {
                        required property var modelData

                        width: (parent.width - parent.spacing * (root.tabs.length - 1)) / root.tabs.length
                        height: 34

                        readonly property bool selected: root.activeTab === modelData.id

                        Rectangle {
                            anchors.fill: parent
                            radius: 10
                            color: selected
                                ? Qt.rgba(Colors.cyan.r, Colors.cyan.g, Colors.cyan.b, 0.16)
                                : tabMouse.containsMouse
                                  ? Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.06)
                                  : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.03)
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: modelData.icon
                                color: selected ? Colors.cyan : Colors.foregroundDim
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 13
                            }

                            Text {
                                text: modelData.label
                                color: selected ? Colors.foreground : Colors.foregroundDim
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }

                        MouseArea {
                            id: tabMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.activeTab = modelData.id
                        }
                    }
                }
            }

            // Overview
            Column {
                width: parent.width
                spacing: 12
                visible: root.activeTab === "overview"

                Grid {
                    width: parent.width
                    columns: root.showGpu ? 4 : 3
                    columnSpacing: 10
                    rowSpacing: 10

                    TelemetryMetricCard {
                        width: (parent.width - parent.columnSpacing * (parent.columns - 1)) / parent.columns
                        icon: "󰻠"
                        iconColor: Colors.accent
                        title: "CPU"
                        headline: Math.round(root.avgCoreUsage()) + "%"
                        subtitle: "Load " + root.loadText()
                        usageRatio: root.avgCoreUsage() / 100
                        usageColor: Format.usageColor(root.avgCoreUsage() / 100, 0.7, 0.9)
                        usageValue: (root.dash.cpu_temp_c || 0) + "°C"
                        usageLabel: "Temp"
                    }

                    TelemetryMetricCard {
                        width: (parent.width - parent.columnSpacing * (parent.columns - 1)) / parent.columns
                        icon: "󰍛"
                        iconColor: Colors.lavender
                        title: "MEMORY"
                        headline: root.formatGiB(root.dash.memory ? root.dash.memory.used_kb : 0, 1)
                        subtitle: root.formatGiB(root.dash.memory ? root.dash.memory.available_kb : 0, 1) + " available"
                        usageRatio: root.memRatio()
                        usageColor: Format.usageColor(root.memRatio(), 0.75, 0.9)
                        usageValue: Math.round(root.memRatio() * 100) + "%"
                        usageLabel: "Used"
                    }

                    TelemetryMetricCard {
                        visible: root.showGpu
                        width: (parent.width - parent.columnSpacing * (parent.columns - 1)) / parent.columns
                        icon: "󰢮"
                        iconColor: Colors.softPeach
                        title: "GPU"
                        headline: (root.dash.gpu ? root.dash.gpu.usage : 0) + "%"
                        subtitle: root.dash.gpu ? Math.round(root.dash.gpu.temp_c) + "°C" + (root.dash.gpu.power_w > 0 ? " · " + Math.round(root.dash.gpu.power_w) + "W" : "") : "—"
                        usageRatio: root.dash.gpu ? root.dash.gpu.usage / 100 : 0
                        usageColor: Format.usageColor(root.dash.gpu ? root.dash.gpu.usage / 100 : 0, 0.7, 0.9)
                        usageValue: root.dash.gpu && root.dash.gpu.vram_total_bytes > 0
                            ? Math.round(root.dash.gpu.vram_used_bytes / root.dash.gpu.vram_total_bytes * 100) + "%"
                            : "—"
                        usageLabel: "VRAM"
                    }

                    TelemetryMetricCard {
                        width: (parent.width - parent.columnSpacing * (parent.columns - 1)) / parent.columns
                        icon: "󰛳"
                        iconColor: Colors.cyan
                        title: "NETWORK"
                        headline: Telemetry.connectivity || "—"
                        subtitle: Telemetry.latencyMs > 0 ? Telemetry.latencyMs + " ms latency" : "No latency sample"
                        usageRatio: -1
                    }

                    TelemetryMetricCard {
                        width: (parent.width - parent.columnSpacing * (parent.columns - 1)) / parent.columns
                        icon: "󰖐"
                        iconColor: Colors.cyan
                        title: "WEATHER"
                        headline: Telemetry.weather !== "" ? Telemetry.weather.replace("°C", "°") : "—"
                        subtitle: Telemetry.updates > 0 ? Telemetry.updates + " package updates" : "Packages up to date"
                        usageRatio: -1
                    }

                    TelemetryMetricCard {
                        width: (parent.width - parent.columnSpacing * (parent.columns - 1)) / parent.columns
                        icon: "󰍹"
                        iconColor: Colors.accent
                        title: "SESSION"
                        headline: root.dash.session && root.dash.session.focused ? root.dash.session.focused.class : "Idle"
                        subtitle: root.gitContext.valid && root.gitContext.repo
                            ? root.gitContext.repo + " · " + root.gitContext.branch
                            : "WS " + (root.dash.session && root.dash.session.focused ? root.dash.session.focused.workspace : "—")
                        usageRatio: -1
                    }
                }

                SectionCard {
                    TelemetrySection {
                        width: parent.width
                        icon: "󰨇"
                        iconColor: Colors.accent
                        title: "HOT PROCESSES"
                        subtitle: "Top CPU right now"
                    }

                    Grid {
                        width: parent.width
                        columns: 2
                        columnSpacing: 16
                        rowSpacing: 4

                        Repeater {
                            model: (root.dash.top_cpu || []).slice(0, 6)

                            Row {
                                width: (parent.width - parent.columnSpacing) / 2
                                spacing: 6

                                Text {
                                    width: 34
                                    text: modelData.cpu.toFixed(0) + "%"
                                    color: Format.usageColor(modelData.cpu / 100, 0.5, 0.8)
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }

                                Text {
                                    width: parent.width - 40
                                    text: modelData.name
                                    color: Colors.foreground
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
            }

            // Compute
            Column {
                width: parent.width
                spacing: 12
                visible: root.activeTab === "compute"

                SectionCard {
                    TelemetrySection {
                        width: parent.width
                        icon: "󰻠"
                        iconColor: Colors.accent
                        title: "CPU CORES"
                        subtitle: (root.dash.cpu_mhz > 0 ? root.dash.cpu_mhz + " MHz · " : "") + "1m load " + (root.dash.load ? root.dash.load[0].toFixed(2) : "—") + " · " + (root.dash.cpu_temp_c || 0) + "°C"
                    }

                    Grid {
                        width: parent.width
                        columns: 16
                        columnSpacing: 4
                        rowSpacing: 4

                        Repeater {
                            model: root.dash.cpu_cores || []

                            Rectangle {
                                width: (parent.width - 15 * parent.columnSpacing) / 16
                                height: 36
                                radius: 4
                                color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.05)

                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: parent.width - 4
                                    height: Math.max(2, (parent.height - 12) * (modelData.usage / 100))
                                    radius: 2
                                    color: Format.usageColor(modelData.usage / 100, 0.7, 0.9)
                                }

                                Text {
                                    anchors.top: parent.top
                                    anchors.topMargin: 2
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.index + 1
                                    color: Colors.foregroundDim
                                    font.pixelSize: 8
                                }
                            }
                        }
                    }
                }

                SectionCard {
                    visible: root.showGpu

                    TelemetrySection {
                        width: parent.width
                        icon: "󰢮"
                        iconColor: Colors.softPeach
                        title: "GRAPHICS"
                        subtitle: {
                            const gpu = root.dash.gpu;
                            if (!gpu)
                                return "—";
                            let text = gpu.usage + "% · " + Math.round(gpu.temp_c) + "°C";
                            if (gpu.power_w > 0)
                                text += " · " + Math.round(gpu.power_w) + "W";
                            if (gpu.fan_rpm > 0)
                                text += " · " + gpu.fan_rpm + " rpm";
                            return text;
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: 12

                        TelemetryUsageBar {
                            width: (parent.width - parent.spacing) / 2
                            label: "GPU"
                            value: (root.dash.gpu ? root.dash.gpu.usage : 0) + "%"
                            ratio: root.dash.gpu ? root.dash.gpu.usage / 100 : 0
                            barColor: Format.usageColor(root.dash.gpu ? root.dash.gpu.usage / 100 : 0, 0.7, 0.9)
                        }

                        TelemetryUsageBar {
                            width: (parent.width - parent.spacing) / 2
                            label: "VRAM"
                            value: root.dash.gpu ? (root.dash.gpu.vram_used_bytes / 1073741824).toFixed(1) + " / " + (root.dash.gpu.vram_total_bytes / 1073741824).toFixed(0) + " GiB" : "—"
                            ratio: root.dash.gpu && root.dash.gpu.vram_total_bytes > 0 ? root.dash.gpu.vram_used_bytes / root.dash.gpu.vram_total_bytes : 0
                            barColor: Colors.softPeach
                        }
                    }
                }

                SectionCard {
                    visible: (root.dash.sensors || []).length > 0

                    TelemetrySection {
                        width: parent.width
                        icon: "󰔏"
                        iconColor: Colors.yellow
                        title: "SENSORS"
                        subtitle: (root.dash.sensors ? root.dash.sensors.length : 0) + " readings"
                    }

                    Flow {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: root.dash.sensors || []

                            Rectangle {
                                height: 26
                                width: sensorLabel.x + sensorLabel.width + 12
                                radius: 13
                                color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.05)
                                border.width: 1
                                border.color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.08)

                                Text {
                                    id: sensorIcon

                                    x: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.temp_c !== undefined ? "󰈸" : "󰖣"
                                    color: modelData.temp_c !== undefined ? Colors.yellow : Colors.lavender
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }

                                Text {
                                    id: sensorLabel

                                    anchors.verticalCenter: parent.verticalCenter
                                    x: sensorIcon.x + sensorIcon.width + 5
                                    text: modelData.name + " " + (modelData.temp_c !== undefined ? modelData.temp_c + "°" : modelData.fan_rpm + " rpm")
                                    color: Colors.foreground
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                }
                            }
                        }
                    }
                }
            }

            // Memory
            Column {
                width: parent.width
                spacing: 12
                visible: root.activeTab === "memory"

                SectionCard {
                    TelemetrySection {
                        width: parent.width
                        icon: "󰍛"
                        iconColor: Colors.lavender
                        title: "MEMORY"
                        subtitle: root.formatGiB(root.dash.memory ? root.dash.memory.used_kb : 0) + " used · " + root.formatGiB(root.dash.memory ? root.dash.memory.available_kb : 0) + " available"
                    }

                    TelemetryUsageBar {
                        width: parent.width
                        label: "RAM"
                        value: Math.round(root.memRatio() * 100) + "%"
                        ratio: root.memRatio()
                        barColor: Format.usageColor(root.memRatio(), 0.75, 0.9)
                    }

                    Grid {
                        width: parent.width
                        columns: 4
                        columnSpacing: 10
                        rowSpacing: 8

                        Repeater {
                            model: [
                                { label: "Total", value: root.formatGiB(root.dash.memory ? root.dash.memory.total_kb : 0, 1) },
                                { label: "Cache", value: root.formatGiB(root.dash.memory ? root.dash.memory.cached_kb : 0, 1) },
                                { label: "Buffers", value: root.formatGiB(root.dash.memory ? root.dash.memory.buffers_kb : 0, 1) },
                                {
                                    label: "Swap",
                                    value: root.dash.memory && root.dash.memory.swap_total_kb > 0
                                        ? root.formatGiB(root.dash.memory.swap_used_kb, 0) + "/" + root.formatGiB(root.dash.memory.swap_total_kb, 0)
                                        : "—",
                                },
                            ]

                            Rectangle {
                                required property var modelData

                                width: (parent.width - parent.columnSpacing * 3) / 4
                                height: 54
                                radius: 10
                                color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.04)

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 3

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: modelData.label
                                        color: Colors.foregroundDim
                                        font.pixelSize: 10
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: modelData.value
                                        color: Colors.foreground
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        visible: root.dash.zram_used_bytes >= 256 * 1024 * 1024
                        height: 34
                        radius: 10
                        color: Qt.rgba(Colors.yellow.r, Colors.yellow.g, Colors.yellow.b, 0.1)

                        Text {
                            anchors.centerIn: parent
                            text: "ZRAM " + Format.byteTextVerbose(root.dash.zram_used_bytes) + " compressed"
                            color: Colors.yellow
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                    }
                }

                SectionCard {
                    TelemetrySection {
                        width: parent.width
                        icon: "󰍛"
                        iconColor: Colors.lavender
                        title: "TOP BY MEMORY"
                        subtitle: "Resident set size"
                    }

                    Grid {
                        width: parent.width
                        columns: 2
                        columnSpacing: 16
                        rowSpacing: 4

                        Repeater {
                            model: root.dash.top_mem || []

                            Row {
                                width: (parent.width - parent.columnSpacing) / 2
                                spacing: 6

                                Text {
                                    width: 42
                                    text: (modelData.rss_kb / 1024).toFixed(0) + "M"
                                    color: Colors.lavender
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }

                                Text {
                                    width: parent.width - 48
                                    text: modelData.name
                                    color: Colors.foreground
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
            }

            // Storage
            Column {
                width: parent.width
                spacing: 12
                visible: root.activeTab === "storage"

                SectionCard {
                    TelemetrySection {
                        width: parent.width
                        icon: "󰋊"
                        iconColor: Colors.softGreen
                        title: "STORAGE"
                        subtitle: (root.dash.mounts ? root.dash.mounts.length : 0) + " mount" + ((root.dash.mounts ? root.dash.mounts.length : 0) === 1 ? "" : "s")
                    }

                    Grid {
                        width: parent.width
                        columns: 2
                        columnSpacing: 12
                        rowSpacing: 10

                        Repeater {
                            model: root.dash.mounts || []

                            Rectangle {
                                width: (parent.width - parent.columnSpacing) / 2
                                radius: 10
                                color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.04)
                                implicitHeight: mountBody.implicitHeight + 20

                                Column {
                                    id: mountBody

                                    anchors {
                                        fill: parent
                                        margins: 10
                                    }
                                    spacing: 6

                                    Row {
                                        width: parent.width

                                        Text {
                                            width: parent.width - percentLabel.width - 8
                                            text: modelData.mount
                                            color: Colors.foreground
                                            font.pixelSize: 12
                                            font.weight: Font.Medium
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            id: percentLabel

                                            text: modelData.percent + "%"
                                            color: Format.usageColor(modelData.percent / 100, 0.8, 0.92)
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                            font.weight: Font.DemiBold
                                        }
                                    }

                                    TelemetryUsageBar {
                                        width: parent.width
                                        label: modelData.used_gib + " / " + modelData.size_gib + " GiB"
                                        value: modelData.avail_gib + " GiB free"
                                        ratio: modelData.percent / 100
                                        barColor: Format.usageColor(modelData.percent / 100, 0.8, 0.92)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Network
            Column {
                width: parent.width
                spacing: 12
                visible: root.activeTab === "network"

                SectionCard {
                    TelemetrySection {
                        width: parent.width
                        icon: "󰛳"
                        iconColor: Colors.cyan
                        title: "NETWORK"
                        subtitle: Telemetry.connectivity + (Telemetry.latencyMs > 0 ? " · " + Telemetry.latencyMs + " ms" : "")
                    }

                    Grid {
                        width: parent.width
                        columns: 2
                        columnSpacing: 10
                        rowSpacing: 8

                        Repeater {
                            model: root.dash.interfaces || []

                            Rectangle {
                                width: (parent.width - parent.columnSpacing) / 2
                                radius: 10
                                color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.04)
                                implicitHeight: ifaceBody.implicitHeight + 20

                                Column {
                                    id: ifaceBody

                                    anchors {
                                        fill: parent
                                        margins: 10
                                    }
                                    spacing: 6

                                    Row {
                                        width: parent.width
                                        spacing: 8

                                        Rectangle {
                                            width: 7
                                            height: 7
                                            radius: 3.5
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: root.interfaceStateColor(modelData.state)
                                        }

                                        Text {
                                            text: modelData.name
                                            color: Colors.foreground
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                        }

                                        Text {
                                            text: modelData.state
                                            color: Colors.foregroundDim
                                            font.pixelSize: 10
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    Text {
                                        width: parent.width
                                        text: modelData.ipv4 || modelData.ipv6 || "No address"
                                        color: Colors.foregroundDim
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                    }

                                    Row {
                                        spacing: 12
                                        visible: modelData.state === "up"

                                        Text {
                                            text: "↓ " + Format.rateTextVerbose(modelData.rx_bps)
                                            color: Colors.cyan
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                        }

                                        Text {
                                            text: "↑ " + Format.rateTextVerbose(modelData.tx_bps)
                                            color: Colors.lavender
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Session
            Column {
                width: parent.width
                spacing: 12
                visible: root.activeTab === "session"

                SectionCard {
                    TelemetrySection {
                        width: parent.width
                        icon: "󰍹"
                        iconColor: Colors.accent
                        title: "DISPLAYS"
                        subtitle: root.dash.session && root.dash.session.focused ? root.dash.session.focused.class + " · WS " + root.dash.session.focused.workspace : "No focused window"
                    }

                    Grid {
                        width: parent.width
                        columns: 2
                        columnSpacing: 10
                        rowSpacing: 8

                        Repeater {
                            model: root.dash.session ? root.dash.session.monitors : []

                            Rectangle {
                                width: (parent.width - parent.columnSpacing) / 2
                                height: 52
                                radius: 10
                                color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.04)

                                Row {
                                    anchors {
                                        fill: parent
                                        margins: 10
                                    }
                                    spacing: 10

                                    Rectangle {
                                        width: 8
                                        height: 8
                                        radius: 4
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: modelData.focused ? Colors.cyan : Colors.foregroundDim
                                    }

                                    Column {
                                        width: parent.width - 18
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 2

                                        Text {
                                            width: parent.width
                                            text: modelData.name
                                            color: Colors.foreground
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                            font.weight: Font.DemiBold
                                        }

                                        Text {
                                            width: parent.width
                                            text: modelData.width + "×" + modelData.height + "@" + modelData.refresh_rate.toFixed(0) + " · WS " + modelData.workspace + " · " + modelData.windows + " win"
                                            color: Colors.foregroundDim
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                SectionCard {
                    TelemetrySection {
                        width: parent.width
                        icon: "󰘬"
                        iconColor: root.gitContext.dirty > 0 ? Colors.yellow : Colors.softGreen
                        title: "GIT"
                        subtitle: root.screenName
                    }

                    Text {
                        width: parent.width
                        text: root.gitContext.valid && root.gitContext.repo
                            ? root.gitContext.repo + " · " + root.gitContext.branch + (root.gitContext.dirty > 0 ? " · " + root.gitContext.dirty + " changed" : " · clean")
                            : "No git context on " + root.screenName
                        color: root.gitContext.dirty > 0 ? Colors.yellow : Colors.foreground
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                    }
                }

                SectionCard {
                    visible: root.observatoryTasks.length > 0 || root.monitorActivities.length > 0

                    TelemetrySection {
                        width: parent.width
                        icon: "󰑮"
                        iconColor: Colors.softPeach
                        title: "ACTIVITY"
                        subtitle: root.observatoryTasks.length + " tasks · " + root.monitorActivities.length + " signals"
                    }

                    Column {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: root.observatoryTasks

                            Row {
                                width: parent.width
                                spacing: 8

                                Text {
                                    text: "󰑮"
                                    color: Colors.softPeach
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }

                                Text {
                                    width: parent.width - 80
                                    text: modelData.title + (modelData.app ? " · " + modelData.app : "")
                                    color: Colors.foreground
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: root.taskElapsed(modelData.elapsed || 0)
                                    color: Colors.foregroundDim
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                }
                            }
                        }

                        Repeater {
                            model: root.monitorActivities

                            Row {
                                width: parent.width
                                spacing: 8

                                Text {
                                    text: modelData.icon || "󰔛"
                                    color: modelData.tint || Colors.accent
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }

                                Text {
                                    width: parent.width - 20
                                    text: modelData.title + (modelData.detail ? " · " + modelData.detail : "")
                                    color: Colors.foreground
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
