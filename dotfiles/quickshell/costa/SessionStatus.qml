import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: root

    property bool dnd: false
    property int notifDisplayed: 0

    readonly property color volumeColor: StageBus.volumeMuted ? Colors.red : Colors.accent
    readonly property color micColor: !StageBus.micAvailable
        ? Colors.foregroundDim
        : StageBus.micMuted ? Colors.red : Colors.softGreen
    // Only DND gets a strong tint — live toasts stay calm so Cursor approvals don't scream.
    readonly property color notifColor: root.dnd ? Colors.accent : Colors.foreground

    signal openFocusRequested

    implicitWidth: row.implicitWidth
    implicitHeight: 36

    function refreshNotifs() {
        dndProc.running = true;
        displayedProc.running = true;
    }

    function toggleDnd() {
        const next = !root.dnd;
        Quickshell.execDetached(["dunstctl", "set-paused", next ? "true" : "false"]);
        root.dnd = next;
        StageBus.push(
            next ? "󰂛" : "󰂚",
            next ? "Focus on" : "Focus off",
            next ? "Notifications paused" : "Notifications resumed",
            -1,
            next ? Colors.accent : Colors.foreground,
            1800,
            25,
            "",
        );
        root.refreshNotifs();
    }

    component StatusChip: Item {
        id: chip

        property string icon
        property string value: ""
        property color accent: Colors.foreground
        property bool enabled: true
        property string tooltip: ""

        signal clicked
        signal rightClicked
        signal wheeled(var event)

        implicitWidth: chipRow.implicitWidth + 14
        implicitHeight: 36

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: chipMouse.containsMouse
                ? Qt.rgba(chip.accent.r, chip.accent.g, chip.accent.b, 0.14)
                : "transparent"

            Behavior on color {
                ColorAnimation {
                    duration: 100
                }
            }
        }

        Row {
            id: chipRow

            anchors.centerIn: parent
            spacing: 5

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: chip.icon
                color: chip.accent
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 16
                opacity: chip.enabled ? 1 : 0.45
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: chip.value !== ""
                text: chip.value
                color: chip.accent
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                opacity: chip.enabled ? 1 : 0.45
            }
        }

        MouseArea {
            id: chipMouse

            anchors.fill: parent
            enabled: chip.enabled
            hoverEnabled: chip.enabled
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: chip.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: event => {
                if (event.button === Qt.RightButton)
                    chip.rightClicked();
                else
                    chip.clicked();
            }
            onWheel: event => chip.wheeled(event)
        }

        BarTooltip {
            hoverTarget: chipMouse
            label: chip.enabled ? chip.tooltip : ""
        }
    }

    Row {
        id: row

        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        StatusChip {
            icon: StageBus.volumeIcon
            value: StageBus.volumeMuted ? "mute" : StageBus.volumePercent + "%"
            accent: root.volumeColor
            tooltip: "Click mute · Scroll volume"
            onClicked: StageBus.toggleMute()
            onWheeled: event => StageBus.adjustVolume(event.angleDelta.y > 0 ? 0.05 : -0.05)
        }

        StatusChip {
            icon: StageBus.micMuted || !StageBus.micAvailable ? "󰍭" : "󰍬"
            accent: root.micColor
            enabled: StageBus.micAvailable
            tooltip: StageBus.micAvailable ? "Click to mute microphone" : "No microphone"
            onClicked: StageBus.toggleMicMute()
        }

        StatusChip {
            icon: root.dnd ? "󰂛" : root.notifDisplayed > 0 ? "󰂞" : "󰂚"
            value: root.notifDisplayed > 0 ? String(root.notifDisplayed) : ""
            accent: root.notifColor
            tooltip: "Click focus history · Right-click DND"
            onClicked: root.openFocusRequested()
            onRightClicked: root.toggleDnd()
        }
    }

    Process {
        id: dndProc

        command: ["dunstctl", "is-paused"]
        stdout: StdioCollector {
            onStreamFinished: root.dnd = text.trim() === "true"
        }
    }

    Process {
        id: displayedProc

        command: ["dunstctl", "count", "displayed"]
        stdout: StdioCollector {
            onStreamFinished: {
                const value = Number(text.trim());
                root.notifDisplayed = Number.isFinite(value) ? value : 0;
            }
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshNotifs()
    }
}
