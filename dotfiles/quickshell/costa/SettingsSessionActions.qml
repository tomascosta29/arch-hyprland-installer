import Quickshell
import QtQuick

Row {
    id: root

    required property var popup

    width: parent.width
    spacing: 8

    Repeater {
        model: [
            {
                icon: "󰌾",
                title: "Lock",
                subtitle: "Session",
                danger: false,
                action: () => Quickshell.execDetached(["loginctl", "lock-session"]),
            },
            {
                icon: "󰸉",
                title: "Theme",
                subtitle: "Switch",
                danger: false,
                action: () => Quickshell.execDetached([
                    Quickshell.env("HOME") + "/.local/bin/costa-utils",
                    "--theme-menu",
                ]),
            },
            {
                icon: "󰐥",
                title: "Power",
                subtitle: "Menu",
                danger: true,
                action: () => {
                    popup.close();
                    PowerBus.requestToggle();
                },
            },
        ]

        Item {
            required property var modelData

            width: (parent.width - parent.spacing * 2) / 3
            height: 68

            Rectangle {
                anchors.fill: parent
                radius: 12
                color: sessionMouse.containsMouse
                    ? (modelData.danger
                        ? Qt.rgba(Colors.red.r, Colors.red.g, Colors.red.b, 0.14)
                        : Colors.backgroundAlt2)
                    : Colors.backgroundAlt1

                Behavior on color {
                    ColorAnimation {
                        duration: 120
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 5

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 32
                    height: 32
                    radius: 16
                    color: modelData.danger
                        ? Qt.rgba(Colors.red.r, Colors.red.g, Colors.red.b, 0.14)
                        : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.06)

                    Text {
                        anchors.centerIn: parent
                        text: modelData.icon
                        color: modelData.danger ? Colors.red : Colors.foreground
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 16
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: modelData.title
                    color: Colors.foreground
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
            }

            MouseArea {
                id: sessionMouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: modelData.action()
            }
        }
    }
}
