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
            icon: popup.persistentState.caffeine ? "󰅶" : "󰾪"
            iconColor: popup.persistentState.caffeine ? Colors.yellow : Colors.foregroundDim
            label: "Keep awake"
            valueText: popup.caffeineSubtitle()
            expandable: true
            expanded: root.expanded
            rowClickable: true
            onExpandRequested: value => popup.caffeineExpanded = value
            onRowClicked: popup.toggleCaffeine()
        }

        SettingsExpandablePanel {
            width: parent.width
            expanded: root.expanded

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.06)
            }

            Text {
                width: parent.width
                text: "Duration"
                color: Colors.foregroundDim
                font.pixelSize: 10
                font.weight: Font.Medium
            }

            Row {
                width: parent.width
                spacing: 8

                Repeater {
                    model: [
                        { label: "30 min", minutes: 30 },
                        { label: "1 hour", minutes: 60 },
                        { label: "2 hours", minutes: 120 },
                        { label: "Indefinite", minutes: 0 },
                    ]

                    Item {
                        required property var modelData

                        width: (parent.width - parent.spacing * 3) / 4
                        height: 34

                        readonly property bool selected: {
                            popup.clockTick; // re-evaluate each second (Date.now is non-notifyable)
                            return popup.persistentState.caffeine
                                && ((modelData.minutes === 0 && !popup.persistentState.caffeineUntil)
                                    || (modelData.minutes > 0
                                        && popup.persistentState.caffeineUntil > 0
                                        && Math.abs(popup.persistentState.caffeineUntil - Math.floor(Date.now() / 1000) - modelData.minutes * 60) < 120));
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 17
                            color: durationMouse.containsMouse || modelData.selected
                                ? Qt.rgba(Colors.yellow.r, Colors.yellow.g, Colors.yellow.b, 0.16)
                                : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.05)
                        }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            color: modelData.selected ? Colors.yellow : Colors.foreground
                            font.pixelSize: 10
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            id: durationMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: popup.setCaffeineDuration(modelData.minutes)
                        }
                    }
                }
            }

            Item {
                width: parent.width
                height: 34

                Rectangle {
                    anchors.fill: parent
                    radius: 17
                    color: offMouse.containsMouse
                        ? Qt.rgba(Colors.red.r, Colors.red.g, Colors.red.b, 0.14)
                        : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.05)
                }

                Text {
                    anchors.centerIn: parent
                    text: "Turn off"
                    color: Colors.foreground
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }

                MouseArea {
                    id: offMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: popup.toggleCaffeine()
                }
            }
        }
    }
}
