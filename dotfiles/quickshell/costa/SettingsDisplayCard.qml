import Quickshell.Hyprland
import QtQuick

Rectangle {
    id: root

    required property var popup
    property bool expanded: false

    width: parent.width
    radius: 12
    color: Colors.backgroundAlt1
    implicitHeight: column.implicitHeight + 24

    Column {
        id: column

        anchors {
            fill: parent
            margins: 12
        }
        spacing: 0

        SettingsSliderRow {
            width: parent.width
            icon: "󰃟"
            iconColor: Colors.yellow
            label: root.expanded ? "Display" : "Brightness"
            valueText: Math.round(popup.brightness) + "%"
            value: popup.brightness / 100
            fillColor: Colors.yellow
            dragging: popup.brightnessDragging
            expandable: popup.hasDisplayExtras
            expanded: root.expanded
            onExpandRequested: value => popup.displayExpanded = value
            onPressed: fraction => {
                popup.brightnessDragging = true;
                popup.setBrightness(fraction * 100);
            }
            onDragged: fraction => popup.setBrightness(fraction * 100)
            onReleased: {
                popup.brightnessDragging = false;
                StageBus.queueBrightness(popup.brightness);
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

            Item {
                width: parent.width
                height: 40

                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    color: nightMouse.containsMouse
                        ? Qt.rgba(Colors.softPeach.r, Colors.softPeach.g, Colors.softPeach.b, 0.14)
                        : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.03)
                }

                Row {
                    anchors {
                        fill: parent
                        leftMargin: 12
                        rightMargin: 12
                    }
                    spacing: 10

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰖔"
                        color: popup.nightLight ? Colors.softPeach : Colors.foregroundDim
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 15
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - toggle.width - 30
                        text: "Night light"
                        color: Colors.foreground
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }

                    Item {
                        id: toggle

                        width: 44
                        height: 22
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: popup.nightLight
                                ? Qt.rgba(Colors.softPeach.r, Colors.softPeach.g, Colors.softPeach.b, 0.85)
                                : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.12)
                        }

                        Rectangle {
                            x: popup.nightLight ? parent.width - width - 2 : 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: 18
                            height: 18
                            radius: width / 2
                            color: Colors.foreground

                            Behavior on x {
                                NumberAnimation {
                                    duration: 120
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                    }
                }

                MouseArea {
                    id: nightMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: popup.toggleNightLight()
                }
            }

            Repeater {
                model: popup.brightnessMonitors

                SettingsSliderRow {
                    required property var modelData

                    width: parent.width
                    icon: "󰍹"
                    iconColor: Colors.yellow
                    label: popup.monitorDisplayLabel(modelData)
                    valueText: Math.round(modelData.brightness) + "%"
                    value: modelData.brightness / 100
                    fillColor: Colors.yellow
                    dragging: popup.monitorBrightnessDragging === modelData.connector
                    onPressed: fraction => {
                        popup.monitorBrightnessDragging = modelData.connector;
                        popup.setMonitorBrightness(modelData.connector, fraction * 100);
                    }
                    onDragged: fraction => popup.setMonitorBrightness(modelData.connector, fraction * 100)
                    onReleased: {
                        popup.monitorBrightnessDragging = "";
                        StageBus.queueBrightness(modelData.brightness);
                    }
                }
            }
        }
    }
}
