import Quickshell
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import QtQuick

PopupWindow {
    id: root

    property Item anchorItem
    property var persistentState

    readonly property int tileHeight: 68
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: root.sink && root.sink.audio ? root.sink.audio : null
    readonly property real volumeMax: 1.5
    readonly property int volumePercent: root.audio ? Math.round(root.audio.volume * 100) : 0
    readonly property var player: StageBus.player
    readonly property bool hasMedia: !!root.player
        && (root.player.trackTitle || root.player.canControl || StageBus.players.length > 0)

    readonly property bool dnd: SettingsBus.dnd
    readonly property bool nightLight: SettingsBus.nightLight
    readonly property real brightness: SettingsBus.brightness
    // Per-second tick so caffeine readouts that use Date.now() (non-notifyable)
    // re-evaluate live instead of freezing until the next open/refresh.
    property int clockTick: 0
    property bool brightnessDragging: false
    property bool volumeDragging: false
    property bool inputVolumeDragging: false
    property bool audioExpanded: false
    property bool networkExpanded: false
    property bool displayExpanded: false
    property bool mediaExpanded: false
    property bool focusExpanded: false
    property bool caffeineExpanded: false
    property int stateRevision: 0
    property int sinkCatalogRevision: 0
    property int sourceCatalogRevision: 0
    property int deviceCatalogRevision: 0
    readonly property int notifDisplayed: SettingsBus.notifDisplayed
    readonly property int notifHistoryCount: SettingsBus.notifHistoryCount
    readonly property var notifHistory: SettingsBus.notifHistory
    readonly property var brightnessMonitors: SettingsBus.brightnessMonitors
    property string monitorBrightnessDragging: ""
    readonly property int notifHistoryLimit: SettingsBus.notifHistoryLimit

    onBrightnessDraggingChanged: SettingsBus.brightnessDragging = root.brightnessDragging
    onMonitorBrightnessDraggingChanged: SettingsBus.monitorBrightnessDragging = root.monitorBrightnessDragging

    readonly property var source: Pipewire.defaultAudioSource
    readonly property var sourceAudio: root.source && root.source.audio ? root.source.audio : null
    readonly property int inputVolumePercent: root.sourceAudio ? Math.round(root.sourceAudio.volume * 100) : 0

    readonly property var outputSinks: {
        root.sinkCatalogRevision;
        const nodes = Pipewire.nodes.values;
        const sinks = [];
        for (let index = 0; index < nodes.length; index++) {
            const node = nodes[index];
            if (node && node.isSink && node.audio && !node.isStream)
                sinks.push(node);
        }
        sinks.sort((left, right) => root.sinkLabel(left).localeCompare(root.sinkLabel(right)));
        return sinks;
    }
    readonly property bool canCycleOutputs: root.outputSinks.length > 1
    readonly property var inputSources: {
        root.sourceCatalogRevision;
        const nodes = Pipewire.nodes.values;
        const sources = [];
        for (let index = 0; index < nodes.length; index++) {
            const node = nodes[index];
            if (node && !node.isSink && node.audio && !node.isStream)
                sources.push(node);
        }
        sources.sort((left, right) => root.nodeLabel(left).localeCompare(root.nodeLabel(right)));
        return sources;
    }
    readonly property bool hasAudioExtras: root.outputSinks.length > 0 || root.inputSources.length > 0

    readonly property var wiredDevices: {
        root.deviceCatalogRevision;
        const devices = Networking.devices.values;
        const wired = [];
        for (let index = 0; index < devices.length; index++) {
            const device = devices[index];
            if (device && device.type === DeviceType.Wired)
                wired.push(device);
        }
        wired.sort((left, right) => left.name.localeCompare(right.name));
        return wired;
    }

    readonly property var primaryWired: {
        for (let index = 0; index < root.wiredDevices.length; index++) {
            if (root.wiredDevices[index].connected)
                return root.wiredDevices[index];
        }
        return root.wiredDevices.length > 0 ? root.wiredDevices[0] : null;
    }

    readonly property string networkIcon: {
        const wired = root.primaryWired;
        if (wired && wired.connected)
            return "󰈀";
        if (wired && wired.hasLink)
            return "󰌗";
        return "󰖪";
    }

    readonly property color networkIconColor: {
        const wired = root.primaryWired;
        if (wired && wired.connected)
            return Colors.softGreen;
        if (wired && wired.hasLink)
            return Colors.yellow;
        return Colors.foregroundDim;
    }

    readonly property bool hasNetworkExtras: root.wiredDevices.length > 0 || Networking.wifiHardwareEnabled
    readonly property bool hasDisplayExtras: true

    visible: false
    implicitWidth: 360
    implicitHeight: content.implicitHeight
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
        // refreshState() is triggered by onVisibleChanged -> else branch when
        // visible flips true below; calling it here too would double every
        // open with two identical 7-process bursts.
        root.visible = true;
        focusGrab.active = true;
    }

    function close() {
        root.visible = false;
        focusGrab.active = false;
    }

    function toggle() {
        if (root.visible)
            root.close();
        else
            root.open();
    }

    function refreshState() {
        root.stateRevision++;
        root.deviceCatalogRevision++;
        SettingsBus.refreshState();
        if (Networking.canCheckConnectivity)
            Networking.checkConnectivity();
    }

    function connectivityLabel() {
        switch (Networking.connectivity) {
        case NetworkConnectivity.Full:
            return "Internet available";
        case NetworkConnectivity.Limited:
            return "Limited connectivity";
        case NetworkConnectivity.Portal:
            return "Sign-in required";
        case NetworkConnectivity.None:
            return "No internet";
        default:
            return "Checking connectivity";
        }
    }

    function connectivityColor() {
        switch (Networking.connectivity) {
        case NetworkConnectivity.Full:
            return Colors.softGreen;
        case NetworkConnectivity.Limited:
            return Colors.yellow;
        case NetworkConnectivity.Portal:
            return Colors.softPeach;
        case NetworkConnectivity.None:
            return Colors.red;
        default:
            return Colors.foregroundDim;
        }
    }

    function networkSubtitle() {
        const wired = root.primaryWired;
        const parts = [];
        if (wired && wired.connected)
            parts.push(root.connectionName(wired));
        else if (wired && wired.hasLink)
            parts.push("Link up");
        else if (root.wiredDevices.length > 0)
            parts.push("Ethernet idle");
        else if (Networking.wifiHardwareEnabled && Networking.wifiEnabled)
            parts.push(root.wifiSubtitle());
        else
            parts.push("No active link");
        parts.push(root.connectivityLabel());
        return parts.join(" · ");
    }

    function connectionName(device) {
        if (!device)
            return "No profile";

        if (device.network && device.network.name)
            return device.network.name;

        const networks = device.networks.values;
        for (let index = 0; index < networks.length; index++) {
            if (networks[index].connected)
                return networks[index].name;
        }

        if (networks.length === 1)
            return networks[0].name;

        return device.connected ? "Connected" : "Not connected";
    }

    function deviceDetail(device) {
        if (!device)
            return "";

        const parts = [device.name];
        if (!device.hasLink)
            parts.push("no link");
        else if (device.linkSpeed > 0)
            parts.push(device.linkSpeed + " Mbps");
        if (device.address)
            parts.push(device.address);

        return parts.join(" · ");
    }

    function networkStateLabel(device) {
        switch (device.state) {
        case ConnectionState.Connected:
            return "Connected";
        case ConnectionState.Connecting:
            return "Connecting";
        case ConnectionState.Disconnecting:
            return "Disconnecting";
        case ConnectionState.Disconnected:
            return "Disconnected";
        default:
            return "Unknown";
        }
    }

    function canCycleConnections(device) {
        if (!device)
            return false;
        return device.networks.values.length > 0;
    }

    function cycleDeviceConnection(device) {
        if (!device)
            return;

        const networks = device.networks.values;
        if (networks.length === 0) {
            if (device.connected)
                device.disconnect();
            return;
        }

        if (networks.length === 1) {
            if (networks[0].connected)
                networks[0].disconnect();
            else
                networks[0].connect();
            return;
        }

        let currentIndex = -1;
        for (let index = 0; index < networks.length; index++) {
            if (networks[index].connected) {
                currentIndex = index;
                break;
            }
        }

        if (currentIndex >= 0)
            networks[currentIndex].disconnect();

        const nextIndex = (currentIndex + 1) % networks.length;
        networks[nextIndex].connect();
    }

    function openNetworkSettings() {
        Quickshell.execDetached(["nm-connection-editor"]);
        root.close();
    }

    function focusSubtitle() {
        const historyPart = root.notifHistoryCount > 0
            ? root.notifHistoryCount + " in history"
            : "No history";
        if (root.dnd) {
            if (root.notifDisplayed > 0)
                return "Paused · " + root.notifDisplayed + " showing · " + historyPart;
            return "Paused · " + historyPart;
        }
        if (root.notifDisplayed > 0)
            return root.notifDisplayed + " notification" + (root.notifDisplayed === 1 ? "" : "s")
                + " · " + historyPart;
        return historyPart;
    }

    function popNotification(id) {
        SettingsBus.popNotification(id);
    }

    function removeNotification(id) {
        SettingsBus.removeNotification(id);
    }

    function clearNotificationHistory() {
        SettingsBus.clearNotificationHistory();
    }

    function closeAllNotifications() {
        SettingsBus.closeAllNotifications();
    }

    function caffeineSubtitle() {
        root.clockTick; // re-evaluate each tick while visible (Date.now is non-notifyable)
        if (!root.persistentState.caffeine)
            return "Disabled";
        if (!root.persistentState.caffeineUntil)
            return "Indefinite";
        const remaining = root.persistentState.caffeineUntil - Math.floor(Date.now() / 1000);
        if (remaining <= 0)
            return "Disabled";
        if (remaining < 3600)
            return Math.ceil(remaining / 60) + " min left";
        return Math.ceil(remaining / 3600) + " hr left";
    }

    function setCaffeineDuration(minutes) {
        root.persistentState.caffeine = true;
        if (minutes <= 0)
            root.persistentState.caffeineUntil = 0;
        else
            root.persistentState.caffeineUntil = Math.floor(Date.now() / 1000) + minutes * 60;
        StageBus.push(
            "󰅶",
            "Keep awake",
            root.caffeineSubtitle(),
            -1,
            Colors.yellow,
            1800,
            20,
            "",
        );
    }

    function toggleCaffeine() {
        if (root.persistentState.caffeine) {
            root.persistentState.caffeine = false;
            root.persistentState.caffeineUntil = 0;
            StageBus.push("󰾪", "Keep awake", "Disabled", -1, Colors.foregroundDim, 1800, 20, "");
            return;
        }
        root.setCaffeineDuration(0);
    }

    function monitorDisplayLabel(monitor) {
        return SettingsBus.monitorDisplayLabel(monitor);
    }

    function setBrightness(percent) {
        SettingsBus.setBrightness(percent);
    }

    function setMonitorBrightness(connector, percent) {
        SettingsBus.setMonitorBrightness(connector, percent);
    }

    function wifiSubtitle() {
        if (!Networking.wifiHardwareEnabled)
            return "Unavailable";
        if (!Networking.wifiEnabled)
            return "Off";
        const devices = Networking.devices.values;
        for (let index = 0; index < devices.length; index++) {
            const device = devices[index];
            if (device.type === DeviceType.Wifi && device.connected)
                return device.network?.name || "Connected";
        }
        return "On";
    }

    function nodeLabel(node) {
        if (!node)
            return "No device";
        return node.description || node.nickname || node.name || "Unknown device";
    }

    function sinkLabel(node) {
        return root.nodeLabel(node);
    }

    function setOutputDevice(node) {
        if (!node)
            return;
        Pipewire.preferredDefaultAudioSink = node;
        root.sinkCatalogRevision++;
    }

    function setInputDevice(node) {
        if (!node)
            return;
        Pipewire.preferredDefaultAudioSource = node;
        root.sourceCatalogRevision++;
    }

    function cycleOutputDevice() {
        const sinks = root.outputSinks;
        if (sinks.length < 2)
            return;

        let currentIndex = 0;
        for (let index = 0; index < sinks.length; index++) {
            if (sinks[index].id === root.sink?.id) {
                currentIndex = index;
                break;
            }
        }
        Pipewire.preferredDefaultAudioSink = sinks[(currentIndex + 1) % sinks.length];
        root.sinkCatalogRevision++;
    }

    function openMixer() {
        Quickshell.execDetached(["pavucontrol"]);
        root.close();
    }

    function toggleNightLight() {
        SettingsBus.toggleNightLight();
    }

    function toggleDnd() {
        SettingsBus.toggleDnd();
    }

    onVisibleChanged: {
        SettingsBus.active = root.visible;
        if (!root.visible) {
            focusGrab.active = false;
            root.audioExpanded = false;
            root.networkExpanded = false;
            root.displayExpanded = false;
            root.mediaExpanded = false;
            root.focusExpanded = false;
            root.caffeineExpanded = false;
        } else {
            root.refreshState();
        }
    }

    HyprlandFocusGrab {
        id: focusGrab

        windows: [root]

        onCleared: root.visible = false
    }

    PwObjectTracker {
        objects: root.outputSinks.concat(root.inputSources)
    }

    Connections {
        target: Pipewire

        function onDefaultAudioSinkChanged() {
            root.sinkCatalogRevision++;
        }

        function onDefaultAudioSourceChanged() {
            root.sourceCatalogRevision++;
        }
    }

    Connections {
        target: Networking

        function onConnectivityChanged() {
            root.deviceCatalogRevision++;
        }
    }

    Timer {
        // While the popup is open, tick once per second so caffeine "X min left"
        // readouts and the duration-pill selection track real time (Date.now()
        // alone cannot trigger re-evaluation).
        interval: 1000
        running: root.visible
        repeat: true
        onTriggered: root.clockTick++
    }

    Rectangle {
        id: panelShadow

        width: parent.width
        height: content.implicitHeight
        radius: Colors.pillRadius
        color: "#000000"
        opacity: 0.22
        anchors.top: content.top
        anchors.topMargin: 6
        anchors.horizontalCenter: content.horizontalCenter
    }

    Rectangle {
        id: content

        width: parent.width
        implicitHeight: body.implicitHeight + 28
        radius: Colors.pillRadius
        color: Qt.rgba(Colors.background.r, Colors.background.g, Colors.background.b, 0.96)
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
            id: body

            anchors {
                fill: parent
                margins: 14
            }
            spacing: 12

            Column {
                width: parent.width
                spacing: 2

                Text {
                    text: "Quick Settings"
                    color: Colors.foreground
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                }

                Text {
                    width: parent.width
                    text: "System controls"
                    color: Colors.foregroundDim
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
            }

            SettingsNetworkCard {
                popup: root
                expanded: root.networkExpanded
            }

            Item {
                width: parent.width
                height: 16

                Text {
                    id: appearanceLabel

                    text: "Display & sound"
                    color: Colors.foregroundDim
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
            }

            SettingsDisplayCard {
                popup: root
                expanded: root.displayExpanded
            }

            SettingsAudioCard {
                popup: root
                expanded: root.audioExpanded
            }

            SettingsMediaCard {
                popup: root
                expanded: root.mediaExpanded
            }

            SettingsFocusCard {
                popup: root
                expanded: root.focusExpanded
            }

            SettingsCaffeineCard {
                popup: root
                expanded: root.caffeineExpanded
            }

            Item {
                width: parent.width
                height: 16

                Text {
                    id: systemLabel

                    text: "System"
                    color: Colors.foregroundDim
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
            }

            SettingsSessionActions {
                popup: root
            }
        }
    }
}
