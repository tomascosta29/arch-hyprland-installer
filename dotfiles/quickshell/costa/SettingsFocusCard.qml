import Quickshell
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
            icon: popup.dnd ? "󰂛" : "󰂚"
            iconColor: popup.dnd ? Colors.accent : Colors.foregroundDim
            label: root.expanded ? "Focus" : "Notifications"
            valueText: popup.focusSubtitle()
            expandable: true
            expanded: root.expanded
            rowClickable: true
            onExpandRequested: value => popup.focusExpanded = value
            onRowClicked: popup.toggleDnd()
        }

        SettingsExpandablePanel {
            width: parent.width
            expanded: root.expanded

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
                            icon: popup.dnd ? "󰂚" : "󰂛",
                            label: popup.dnd ? "Resume" : "Pause",
                            accent: Colors.accent,
                            action: () => popup.toggleDnd(),
                        },
                        {
                            icon: "󰅖",
                            label: "Close all",
                            accent: Colors.softPeach,
                            action: () => popup.closeAllNotifications(),
                        },
                        {
                            icon: "󰧧",
                            label: "Clear history",
                            accent: Colors.foregroundDim,
                            action: () => popup.clearNotificationHistory(),
                        },
                    ]

                    Item {
                        required property var modelData

                        width: (parent.width - parent.spacing * 2) / 3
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
                            spacing: 5

                            Text {
                                text: modelData.icon
                                color: modelData.accent
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                            }

                            Text {
                                text: modelData.label
                                color: Colors.foreground
                                font.pixelSize: 10
                                font.weight: Font.Medium
                            }
                        }

                        MouseArea {
                            id: actionMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                modelData.action();
                                popup.refreshState();
                            }
                        }
                    }
                }
            }

            Text {
                width: parent.width
                text: "Recent"
                color: Colors.foregroundDim
                font.pixelSize: 10
                font.weight: Font.Medium
                topPadding: 2
            }

            Text {
                width: parent.width
                visible: popup.notifHistory.length === 0
                text: "No notification history"
                color: Colors.foregroundDim
                font.pixelSize: 11
            }

            Repeater {
                model: popup.notifHistory

                Rectangle {
                    required property var modelData

                    width: parent.width
                    radius: 10
                    color: historyMouse.containsMouse
                        ? Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.06)
                        : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.03)
                    implicitHeight: historyBody.implicitHeight + 16

                    Column {
                        id: historyBody

                        anchors {
                            fill: parent
                            margins: 10
                            rightMargin: 36
                        }
                        spacing: 2

                        Text {
                            width: parent.width
                            text: modelData.appname
                            color: Colors.foregroundDim
                            font.pixelSize: 10
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: modelData.summary
                            color: Colors.foreground
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }

                        Text {
                            width: parent.width
                            visible: modelData.body.length > 0 && modelData.body !== modelData.summary
                            text: modelData.body
                            color: Colors.foregroundDim
                            font.pixelSize: 10
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                    }

                    MouseArea {
                        id: historyMouse

                        anchors.fill: parent
                        anchors.rightMargin: 34
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: popup.popNotification(modelData.id)
                    }

                    Item {
                        width: 28
                        height: 28
                        anchors {
                            right: parent.right
                            rightMargin: 6
                            verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 14
                            color: dismissMouse.containsMouse
                                ? Qt.rgba(Colors.red.r, Colors.red.g, Colors.red.b, 0.16)
                                : "transparent"
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "󰅖"
                            color: dismissMouse.containsMouse ? Colors.red : Colors.foregroundDim
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                        }

                        MouseArea {
                            id: dismissMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: popup.removeNotification(modelData.id)
                        }
                    }
                }
            }

            Text {
                width: parent.width
                visible: popup.notifHistoryCount > popup.notifHistory.length
                text: "+" + (popup.notifHistoryCount - popup.notifHistory.length) + " older in history"
                color: Colors.foregroundDim
                font.pixelSize: 10
            }
        }
    }
}
