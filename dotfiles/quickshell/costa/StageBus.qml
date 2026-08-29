pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import QtQuick

Singleton {
    id: root

    signal eventRequested(string icon, string title, string detail, real progress, color tint, int duration, int priority, string action)

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var sinkAudio: root.sink && root.sink.audio ? root.sink.audio : null
    readonly property var sourceAudio: root.source && root.source.audio ? root.source.audio : null
    readonly property bool volumeMuted: !!(root.sinkAudio && root.sinkAudio.muted)
    readonly property int volumePercent: root.sinkAudio ? Math.round(root.sinkAudio.volume * 100) : 0
    readonly property string volumeIcon: root.volumeMuted
        ? "󰝟"
        : root.volumePercent >= 66 ? "󰕾" : root.volumePercent >= 33 ? "󰖀" : "󰕿"
    readonly property bool micMuted: !!(root.sourceAudio && root.sourceAudio.muted)
    readonly property bool micAvailable: !!root.sourceAudio
    property int mediaRevision: 0
    property string preferredPlayerDbusName: ""
    property var players: {
        root.mediaRevision;
        return root.listPlayers(Mpris.players.values);
    }
    property var player: {
        root.mediaRevision;
        return root.selectPlayer(Mpris.players.values);
    }
    property string lastTrack: ""
    property bool lastPlaying: false
    property bool observersReady: false
    property real pendingBrightness: -1

    function push(icon, title, detail, progress, tint, duration, priority, action) {
        eventRequested(icon || "", title || "", detail || "", progress === undefined ? -1 : progress, tint || Colors.accent, duration || 2200, priority || 0, action || "");
    }

    function isIgnoredPlayer(candidate) {
        if (!candidate)
            return true;
        const identity = (candidate.identity || "").toLowerCase();
        return identity.includes("playerctld");
    }

    function listPlayers(players) {
        const items = [];
        for (let index = 0; index < players.length; index++) {
            const candidate = players[index];
            if (root.isIgnoredPlayer(candidate))
                continue;
            if (!candidate.canControl && !candidate.trackTitle)
                continue;
            items.push(candidate);
        }
        items.sort((left, right) => {
            const leftName = (left.identity || left.dbusName || "").toLowerCase();
            const rightName = (right.identity || right.dbusName || "").toLowerCase();
            return leftName.localeCompare(rightName);
        });
        return items;
    }

    function selectPlayer(players) {
        const available = root.listPlayers(players);
        if (available.length === 0)
            return null;

        if (root.preferredPlayerDbusName) {
            for (let index = 0; index < available.length; index++) {
                if (available[index].dbusName === root.preferredPlayerDbusName)
                    return available[index];
            }
        }

        for (let index = 0; index < available.length; index++) {
            if (available[index].canControl && available[index].isPlaying)
                return available[index];
        }
        for (let index = 0; index < available.length; index++) {
            if (available[index].canControl && available[index].trackTitle)
                return available[index];
        }
        return available[0];
    }

    function setPreferredPlayer(player) {
        if (!player || root.isIgnoredPlayer(player)) {
            root.preferredPlayerDbusName = "";
            root.mediaRevision++;
            return;
        }
        root.preferredPlayerDbusName = player.dbusName || "";
        root.mediaRevision++;
        root.revealMedia(true);
    }

    function playerLabel(player) {
        if (!player)
            return "No player";
        return player.identity || player.desktopEntry || player.dbusName || "Player";
    }

    function revealVolume() {
        if (!root.sinkAudio)
            return;

        const audio = root.sinkAudio;
        const percent = Math.round(audio.volume * 100);
        root.push(audio.muted ? "󰝟" : percent >= 66 ? "󰕾" : percent >= 33 ? "󰖀" : "󰕿", audio.muted ? "Muted" : "Volume", audio.muted ? "Click to unmute" : percent + "%", audio.muted ? 0 : Math.min(1, audio.volume), audio.muted ? Colors.red : Colors.accent, 1800, 40, "volume-mute");
    }

    function revealBrightness(percent) {
        const value = Math.round(Math.max(0, Math.min(100, Number(percent) || 0)));
        root.push(
            value >= 70 ? "󰃠" : value >= 35 ? "󰃟" : "󰃞",
            "Brightness",
            value + "%",
            value / 100,
            Colors.yellow,
            1800,
            40,
            "",
        );
    }

    function revealTheme(name) {
        root.push(
            "󰏘",
            "Theme applied",
            name || "Desktop theme",
            -1,
            Colors.lavender,
            2400,
            30,
            "",
        );
    }

    function queueBrightness(percent) {
        root.pendingBrightness = percent;
        brightnessRevealTimer.restart();
    }

    function adjustVolume(delta) {
        if (!root.sinkAudio)
            return;

        const audio = root.sinkAudio;
        if (audio.muted)
            audio.muted = false;
        audio.volume = Math.max(0, Math.min(1.5, audio.volume + delta));
        volumeRevealTimer.restart();
    }

    function toggleMute() {
        if (!root.sinkAudio)
            return;
        root.sinkAudio.muted = !root.sinkAudio.muted;
        volumeRevealTimer.restart();
    }

    function toggleMicMute() {
        if (!root.sourceAudio)
            return;
        root.sourceAudio.muted = !root.sourceAudio.muted;
        root.push(
            root.sourceAudio.muted ? "󰍭" : "󰍬",
            root.sourceAudio.muted ? "Microphone muted" : "Microphone live",
            root.sourceAudio.muted ? "Click to unmute" : "Listening",
            -1,
            root.sourceAudio.muted ? Colors.red : Colors.softGreen,
            1800,
            35,
            "",
        );
    }

    function revealMedia(force) {
        if (!root.player)
            return;

        const title = root.player.trackTitle || "Unknown track";
        const playing = root.player.isPlaying;
        if (!force && title === root.lastTrack && playing === root.lastPlaying)
            return;

        root.lastTrack = title;
        root.lastPlaying = playing;
        root.push(playing ? "󰐊" : "󰏤", title, root.player.trackArtist || root.player.identity || "", -1, Colors.lavender, 3600, 25, "media-toggle");
    }

    function revealWorkspace() {
        const workspace = Hyprland.focusedWorkspace;
        if (!workspace)
            return;

        const count = workspace.toplevels ? workspace.toplevels.values.length : 0;
        root.push("󰍹", "Workspace " + workspace.id, count === 0 ? "Empty" : count + (count === 1 ? " window" : " windows"), -1, Colors.accent, 1250, 10, "");
    }

    function activate(action) {
        if (action === "volume-mute") {
            root.toggleMute();
        } else if (action === "media-toggle" && root.player) {
            root.player.togglePlaying();
        }
    }

    function wheel(action, delta) {
        if (action === "volume-mute") {
            root.adjustVolume(delta > 0 ? 0.05 : -0.05);
        } else if (action === "media-toggle" && root.player) {
            if (delta > 0 && root.player.canGoPrevious)
                root.player.previous();
            else if (delta < 0 && root.player.canGoNext)
                root.player.next();
        }
    }

    onPlayerChanged: {
        if (root.observersReady && root.player)
            root.revealMedia(true);
        else {
            root.lastTrack = root.player ? root.player.trackTitle : "";
            root.lastPlaying = root.player ? root.player.isPlaying : false;
        }
    }

    PwObjectTracker {
        objects: root.sink && root.source ? [root.sink, root.source] : root.sink ? [root.sink] : root.source ? [root.source] : []
    }

    Connections {
        target: root.sink && root.sink.audio ? root.sink.audio : null

        function onVolumesChanged() {
            if (root.observersReady)
                volumeRevealTimer.restart();
        }

        function onMutedChanged() {
            if (root.observersReady)
                volumeRevealTimer.restart();
        }
    }

    Connections {
        target: root.player

        function onTrackTitleChanged() {
            if (root.observersReady)
                mediaRevealTimer.restart();
        }

        function onIsPlayingChanged() {
            if (root.observersReady)
                mediaRevealTimer.restart();
        }
    }

    Connections {
        target: Hyprland

        function onFocusedWorkspaceChanged() {
            if (root.observersReady)
                root.revealWorkspace();
        }
    }

    Timer {
        interval: 700
        running: true
        onTriggered: {
            root.lastTrack = root.player ? root.player.trackTitle : "";
            root.lastPlaying = root.player ? root.player.isPlaying : false;
            root.observersReady = true;
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        // Only re-derive the player list while MPRIS is actually publishing
        // players; with none present the binding recompute below is pure waste
        // and fires every 2s for the whole process lifetime.
        onTriggered: {
            if (Mpris.players.values.length > 0)
                root.mediaRevision++;
        }
    }

    Timer {
        id: volumeRevealTimer

        interval: 70
        onTriggered: root.revealVolume()
    }

    Timer {
        id: mediaRevealTimer

        interval: 80
        onTriggered: root.revealMedia(false)
    }

    Timer {
        id: brightnessRevealTimer

        interval: 70
        onTriggered: {
            if (root.pendingBrightness >= 0)
                root.revealBrightness(root.pendingBrightness);
            root.pendingBrightness = -1;
        }
    }
}
