import QtQuick

Rectangle {
    id: root

    required property var popup
    property bool expanded: false
    property bool seekDragging: false
    property real seekPosition: 0
    property int positionTick: 0

    readonly property var player: StageBus.player
    readonly property var players: StageBus.players
    readonly property bool canSeek: !!(root.player
        && root.player.positionSupported
        && root.player.lengthSupported
        && root.player.length > 0
        && root.player.canSeek)
    readonly property real trackLength: root.player && root.player.lengthSupported ? root.player.length : 0
    readonly property real trackPosition: {
        root.positionTick;
        if (root.seekDragging)
            return root.seekPosition;
        return root.player && root.player.positionSupported ? root.player.position : 0;
    }
    readonly property real seekFraction: root.trackLength > 0
        ? Math.max(0, Math.min(1, root.trackPosition / root.trackLength))
        : 0

    width: parent.width
    visible: popup.hasMedia || root.players.length > 0
    radius: 12
    color: Colors.backgroundAlt1
    implicitHeight: column.implicitHeight + 24

    function formatTime(seconds) {
        if (!Number.isFinite(seconds) || seconds < 0)
            return "0:00";
        const total = Math.floor(seconds);
        const mins = Math.floor(total / 60);
        const secs = total % 60;
        return mins + ":" + (secs < 10 ? "0" : "") + secs;
    }

    function setSeekFraction(fraction) {
        if (!root.player || !root.canSeek)
            return;
        const next = Math.max(0, Math.min(1, fraction)) * root.trackLength;
        root.seekPosition = next;
        root.player.position = next;
    }

    Timer {
        interval: 500
        running: root.visible && !!root.player && root.player.isPlaying && !root.seekDragging
        repeat: true
        onTriggered: {
            if (root.player)
                root.player.positionChanged();
            root.positionTick++;
        }
    }

    Connections {
        target: root.player

        function onPositionChanged() {
            if (!root.seekDragging)
                root.positionTick++;
        }

        function onLengthChanged() {
            root.positionTick++;
        }
    }

    Column {
        id: column

        anchors {
            fill: parent
            margins: 12
        }
        spacing: 0

        Item {
            width: parent.width
            height: 32

            Rectangle {
                id: artBadge

                width: 32
                height: 32
                anchors {
                    left: parent.left
                    verticalCenter: parent.verticalCenter
                }
                radius: 10
                color: Qt.rgba(Colors.lavender.r, Colors.lavender.g, Colors.lavender.b, 0.16)

                Text {
                    anchors.centerIn: parent
                    text: root.player?.isPlaying ? "󰐊" : "󰏤"
                    color: Colors.lavender
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 15
                }
            }

            Item {
                id: expandButton

                width: 32
                height: 32
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }

                Text {
                    anchors.centerIn: parent
                    text: "󰅀"
                    color: expandMouse.containsMouse ? Colors.foreground : Colors.foregroundDim
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 14
                    rotation: root.expanded ? 180 : 0

                    Behavior on rotation {
                        NumberAnimation {
                            duration: 180
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                MouseArea {
                    id: expandMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: popup.mediaExpanded = !popup.mediaExpanded
                }
            }

            Item {
                id: playButton

                width: 32
                height: 32
                anchors {
                    right: expandButton.left
                    rightMargin: 12
                    verticalCenter: parent.verticalCenter
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 16
                    color: playMouse.containsMouse
                        ? Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.08)
                        : "transparent"
                }

                Text {
                    anchors.centerIn: parent
                    text: root.player && root.player.isPlaying ? "󰏤" : "󰐊"
                    color: playMouse.containsMouse ? Colors.foreground : Colors.foregroundDim
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 16
                }

                MouseArea {
                    id: playMouse

                    anchors.fill: parent
                    hoverEnabled: !!(root.player && root.player.canControl)
                    enabled: !!(root.player && root.player.canControl)
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.player.togglePlaying()
                }
            }

            Column {
                anchors {
                    left: artBadge.right
                    leftMargin: 12
                    right: playButton.left
                    rightMargin: 12
                    verticalCenter: parent.verticalCenter
                }
                spacing: 2

                Text {
                    width: parent.width
                    text: root.player?.trackTitle || "Unknown track"
                    color: Colors.foreground
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }

                Text {
                    width: parent.width
                    text: root.player?.trackArtist || StageBus.playerLabel(root.player)
                    color: Colors.foregroundDim
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
            }
        }

        SettingsExpandablePanel {
            width: parent.width
            expanded: root.expanded

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.06)
            }

            SettingsSliderRow {
                width: parent.width
                visible: root.canSeek
                icon: "󰐑"
                iconColor: Colors.lavender
                label: root.formatTime(root.trackPosition)
                valueText: root.formatTime(root.trackLength)
                value: root.seekFraction
                fillColor: Colors.lavender
                dragging: root.seekDragging
                onPressed: fraction => {
                    root.seekDragging = true;
                    root.setSeekFraction(fraction);
                }
                onDragged: fraction => root.setSeekFraction(fraction)
                onReleased: root.seekDragging = false
                onWheeled: delta => {
                    if (!root.player || !root.canSeek)
                        return;
                    const step = delta > 0 ? 5 : -5;
                    root.player.seek(step);
                    root.positionTick++;
                }
            }

            Text {
                width: parent.width
                visible: root.players.length > 1
                text: "Players"
                color: Colors.foregroundDim
                font.pixelSize: 10
                font.weight: Font.Medium
            }

            Flow {
                width: parent.width
                spacing: 6
                visible: root.players.length > 1

                Repeater {
                    model: root.players

                    Item {
                        required property var modelData

                        readonly property bool selected: root.player && modelData.dbusName === root.player.dbusName
                        readonly property string label: StageBus.playerLabel(modelData)

                        width: Math.min(parent.width, chipLabel.implicitWidth + 20)
                        height: 28

                        Rectangle {
                            anchors.fill: parent
                            radius: 14
                            color: playerChipMouse.containsMouse || selected
                                ? Qt.rgba(Colors.lavender.r, Colors.lavender.g, Colors.lavender.b, 0.18)
                                : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.05)
                        }

                        Text {
                            id: chipLabel

                            anchors.centerIn: parent
                            text: label
                            color: selected ? Colors.lavender : Colors.foreground
                            font.pixelSize: 10
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            id: playerChipMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: StageBus.setPreferredPlayer(modelData)
                        }
                    }
                }
            }

            Row {
                width: parent.width
                spacing: 8

                Repeater {
                    model: [
                        {
                            icon: "󰒮",
                            enabled: !!(root.player && root.player.canGoPrevious),
                            action: () => root.player.previous(),
                        },
                        {
                            icon: root.player && root.player.isPlaying ? "󰏤" : "󰐊",
                            enabled: !!(root.player && root.player.canControl),
                            action: () => root.player.togglePlaying(),
                        },
                        {
                            icon: "󰒭",
                            enabled: !!(root.player && root.player.canGoNext),
                            action: () => root.player.next(),
                        },
                    ]

                    Item {
                        required property var modelData

                        width: (parent.width - parent.spacing * 2) / 3
                        height: 38
                        opacity: modelData.enabled ? 1 : 0.3

                        Rectangle {
                            anchors.fill: parent
                            radius: 19
                            color: mediaBtn.containsMouse && modelData.enabled
                                ? Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.08)
                                : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.03)
                        }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.icon
                            color: mediaBtn.containsMouse && modelData.enabled ? Colors.foreground : Colors.foregroundDim
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 17
                        }

                        MouseArea {
                            id: mediaBtn

                            anchors.fill: parent
                            hoverEnabled: modelData.enabled
                            cursorShape: modelData.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            enabled: modelData.enabled
                            onClicked: modelData.action()
                        }
                    }
                }
            }
        }
    }
}
