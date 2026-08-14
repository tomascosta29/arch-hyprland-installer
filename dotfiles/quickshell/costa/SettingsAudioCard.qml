import Quickshell
import QtQuick

Rectangle {
    id: root

    required property var popup
    property bool expanded: false

    width: parent.width
    radius: 12
    color: Colors.backgroundAlt1
    implicitHeight: soundColumn.implicitHeight + 24

    Column {
        id: soundColumn

        anchors {
            fill: parent
            margins: 12
        }
        spacing: 0

        SettingsSliderRow {
            id: volumeRow

            width: parent.width
            icon: popup.audio && popup.audio.muted ? "󰝟" : popup.volumePercent >= 66 ? "󰕾" : popup.volumePercent >= 33 ? "󰖀" : "󰕿"
            iconColor: popup.audio && popup.audio.muted ? Colors.red : Colors.accent
            label: root.expanded ? "Sound" : "Volume"
            valueText: popup.audio && popup.audio.muted ? "Muted" : popup.volumePercent + "%"
            value: popup.audio ? Math.min(1, popup.audio.volume / popup.volumeMax) : 0
            referenceValue: 1 / popup.volumeMax
            fillColor: popup.audio && popup.audio.muted ? Colors.red : Colors.accent
            dragging: popup.volumeDragging
            iconClickable: true
            expandable: popup.hasAudioExtras
            expanded: root.expanded
            onExpandRequested: value => popup.audioExpanded = value
            onIconClicked: StageBus.toggleMute()
            onPressed: fraction => {
                if (!popup.audio)
                    return;
                popup.volumeDragging = true;
                if (popup.audio.muted)
                    popup.audio.muted = false;
                popup.audio.volume = fraction * popup.volumeMax;
            }
            onDragged: fraction => {
                if (!popup.audio)
                    return;
                if (popup.audio.muted)
                    popup.audio.muted = false;
                popup.audio.volume = fraction * popup.volumeMax;
            }
            onReleased: popup.volumeDragging = false
            onWheeled: delta => StageBus.adjustVolume(delta > 0 ? 0.05 : -0.05)
        }

        Item {
            width: parent.width
            height: root.expanded ? soundExtras.implicitHeight + 12 : 0
            clip: true

            Behavior on height {
                NumberAnimation {
                    duration: 200
                    easing.type: Easing.OutCubic
                }
            }

            Column {
                id: soundExtras

                width: parent.width
                topPadding: 12
                spacing: 8

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.06)
                }

                Row {
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: [
                            {
                                icon: popup.audio && popup.audio.muted ? "󰝟" : "󰕿",
                                label: popup.audio && popup.audio.muted ? "Unmute" : "Mute",
                                accent: popup.audio && popup.audio.muted ? Colors.red : Colors.accent,
                                action: () => StageBus.toggleMute(),
                            },
                            {
                                icon: "󰒃",
                                label: "Mixer",
                                accent: Colors.accent,
                                action: () => popup.openMixer(),
                            },
                        ]

                        Item {
                            required property var modelData

                            width: (parent.width - parent.spacing) / 2
                            height: 34

                            Rectangle {
                                anchors.fill: parent
                                radius: 17
                                color: actionMouse.containsMouse
                                    ? Qt.rgba(modelData.accent.r, modelData.accent.g, modelData.accent.b, 0.16)
                                    : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.05)
                            }

                            Row {
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    text: modelData.icon
                                    color: modelData.accent
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                }

                                Text {
                                    text: modelData.label
                                    color: Colors.foreground
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }
                            }

                            MouseArea {
                                id: actionMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: modelData.action()
                            }
                        }
                    }
                }

                Text {
                    width: parent.width
                    visible: popup.outputSinks.length > 0
                    text: "Output"
                    color: Colors.foregroundDim
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    topPadding: 2
                }

                Repeater {
                    model: popup.outputSinks

                    SettingsAudioDeviceRow {
                        width: parent.width
                        required property var modelData

                        node: modelData
                        selected: popup.sink && modelData.id === popup.sink.id
                        accentColor: Colors.accent
                        deviceIcon: "󰓃"
                        onActivated: popup.setOutputDevice(modelData)
                    }
                }

                Text {
                    width: parent.width
                    visible: popup.inputSources.length > 0
                    text: "Input"
                    color: Colors.foregroundDim
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    topPadding: popup.outputSinks.length > 0 ? 4 : 2
                }

                Repeater {
                    model: popup.inputSources

                    SettingsAudioDeviceRow {
                        width: parent.width
                        required property var modelData

                        node: modelData
                        selected: popup.source && modelData.id === popup.source.id
                        accentColor: Colors.softGreen
                        deviceIcon: "󰍬"
                        onActivated: popup.setInputDevice(modelData)
                    }
                }

                SettingsSliderRow {
                    width: parent.width
                    visible: !!popup.sourceAudio
                    icon: popup.sourceAudio && popup.sourceAudio.muted ? "󰍭" : "󰍬"
                    iconColor: popup.sourceAudio && popup.sourceAudio.muted ? Colors.red : Colors.softGreen
                    label: "Microphone"
                    valueText: popup.sourceAudio && popup.sourceAudio.muted ? "Muted" : popup.inputVolumePercent + "%"
                    value: popup.sourceAudio ? Math.min(1, popup.sourceAudio.volume) : 0
                    fillColor: popup.sourceAudio && popup.sourceAudio.muted ? Colors.red : Colors.softGreen
                    dragging: popup.inputVolumeDragging
                    iconClickable: !!popup.sourceAudio
                    onIconClicked: {
                        if (!popup.sourceAudio)
                            return;
                        popup.sourceAudio.muted = !popup.sourceAudio.muted;
                    }
                    onPressed: fraction => {
                        if (!popup.sourceAudio)
                            return;
                        popup.inputVolumeDragging = true;
                        if (popup.sourceAudio.muted)
                            popup.sourceAudio.muted = false;
                        popup.sourceAudio.volume = fraction;
                    }
                    onDragged: fraction => {
                        if (!popup.sourceAudio)
                            return;
                        if (popup.sourceAudio.muted)
                            popup.sourceAudio.muted = false;
                        popup.sourceAudio.volume = fraction;
                    }
                    onReleased: popup.inputVolumeDragging = false
                }
            }
        }
    }
}
