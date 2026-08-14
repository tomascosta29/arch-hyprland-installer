import Quickshell
import Quickshell.Hyprland
import Quickshell.Networking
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

        SettingsStatusRow {
            width: parent.width
            icon: popup.networkIcon
            iconColor: popup.networkIconColor
            label: root.expanded ? "Network" : "Network"
            valueText: popup.networkSubtitle()
            expandable: popup.hasNetworkExtras
            expanded: root.expanded
            iconClickable: true
            onExpandRequested: value => popup.networkExpanded = value
            onIconClicked: {
                if (Networking.canCheckConnectivity)
                    Networking.checkConnectivity();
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

            Repeater {
                model: popup.wiredDevices

                Rectangle {
                    required property var modelData

                    width: parent.width
                    radius: 10
                    color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.03)
                    implicitHeight: deviceBody.implicitHeight + 16

                    Column {
                        id: deviceBody

                        anchors {
                            fill: parent
                            margins: 10
                        }
                        spacing: 4

                        Row {
                            width: parent.width
                            spacing: 8

                            Text {
                                width: parent.width - stateLabel.implicitWidth - parent.spacing
                                text: modelData.name
                                color: Colors.foreground
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }

                            Text {
                                id: stateLabel

                                text: popup.networkStateLabel(modelData)
                                color: modelData.connected ? Colors.softGreen : Colors.foregroundDim
                                font.pixelSize: 10
                            }
                        }

                        Text {
                            width: parent.width
                            text: popup.deviceDetail(modelData)
                            color: Colors.foregroundDim
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }

                        Item {
                            width: parent.width
                            height: 18

                            Text {
                                anchors.fill: parent
                                text: popup.connectionName(modelData)
                                color: profileMouse.containsMouse && popup.canCycleConnections(modelData)
                                    ? Colors.foreground
                                    : Colors.foregroundDim
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                verticalAlignment: Text.AlignVCenter
                            }

                            MouseArea {
                                id: profileMouse

                                anchors.fill: parent
                                hoverEnabled: popup.canCycleConnections(modelData)
                                cursorShape: popup.canCycleConnections(modelData)
                                    ? Qt.PointingHandCursor
                                    : Qt.ArrowCursor
                                onClicked: popup.cycleDeviceConnection(modelData)
                            }
                        }
                    }
                }
            }

            Text {
                width: parent.width
                visible: popup.wiredDevices.length === 0
                text: "No ethernet interfaces found"
                color: Colors.foregroundDim
                font.pixelSize: 11
            }

            Row {
                width: parent.width
                spacing: 8
                height: 34
                visible: Networking.wifiHardwareEnabled

                Text {
                    width: parent.width - wifiToggle.width - parent.spacing
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: "Wi-Fi · " + popup.wifiSubtitle()
                    color: Colors.foregroundDim
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }

                Item {
                    id: wifiToggle

                    width: 44
                    height: 22
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        anchors.fill: parent
                        radius: height / 2
                        color: Networking.wifiEnabled
                            ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.85)
                            : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.12)
                    }

                    Rectangle {
                        x: Networking.wifiEnabled ? parent.width - width - 2 : 2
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

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                    }
                }
            }

            Item {
                width: parent.width
                height: 34

                Rectangle {
                    anchors.fill: parent
                    radius: 17
                    color: settingsMouse.containsMouse
                        ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.16)
                        : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.05)
                }

                Row {
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        text: "󰒃"
                        color: Colors.accent
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 13
                    }

                    Text {
                        text: "Network settings"
                        color: Colors.foreground
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }
                }

                MouseArea {
                    id: settingsMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: popup.openNetworkSettings()
                }
            }

            Item {
                width: parent.width
                height: 34

                Rectangle {
                    anchors.fill: parent
                    radius: 17
                    color: bluetoothMouse.containsMouse
                        ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.16)
                        : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.05)
                }

                Row {
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        text: "󰂯"
                        color: Colors.accent
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 13
                    }

                    Text {
                        text: "Bluetooth devices"
                        color: Colors.foreground
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }
                }

                MouseArea {
                    id: bluetoothMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached([
                        Quickshell.env("HOME") + "/.local/bin/costa-utils",
                        "--bluetooth-menu"
                    ])
                }
            }
        }
    }
}
