import QtQuick

Item {
    id: root

    property string icon
    property color iconColor: Colors.accent
    property string label
    property string valueText
    property real value
    property color fillColor: Colors.accent
    property bool dragging
    property real referenceValue: -1
    property bool iconClickable: false
    property bool expandable: false
    property bool expanded: false

    signal pressed(real fraction)
    signal iconClicked()
    signal expandRequested(bool value)
    signal dragged(real fraction)
    signal released()
    signal wheeled(real delta)

    implicitHeight: 48
    activeFocusOnTab: true

    Keys.onLeftPressed: root.wheeled(-1)
    Keys.onDownPressed: root.wheeled(-1)
    Keys.onRightPressed: root.wheeled(1)
    Keys.onUpPressed: root.wheeled(1)

    Row {
        width: parent.width
        spacing: 12

        Rectangle {
            width: 32
            height: 32
            anchors.verticalCenter: parent.verticalCenter
            radius: 16
            color: iconMouse.containsMouse && root.iconClickable
                ? Qt.rgba(root.iconColor.r, root.iconColor.g, root.iconColor.b, 0.20)
                : Qt.rgba(root.iconColor.r, root.iconColor.g, root.iconColor.b, 0.12)

            Text {
                anchors.centerIn: parent
                text: root.icon
                color: root.iconColor
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 15
            }

            MouseArea {
                id: iconMouse

                anchors.fill: parent
                enabled: root.iconClickable
                hoverEnabled: root.iconClickable
                cursorShape: root.iconClickable ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.iconClicked()
            }
        }

        Column {
            width: parent.width - 44
            spacing: 6

            Row {
                width: parent.width
                spacing: 4

                Text {
                    id: titleLabel

                    text: root.label
                    color: Colors.foreground
                    font.pixelSize: 13
                    font.weight: Font.Medium
                }

                Text {
                    width: parent.width - titleLabel.implicitWidth - expandButton.width - parent.spacing
                    horizontalAlignment: Text.AlignRight
                    text: root.valueText
                    color: Colors.foregroundDim
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    elide: Text.ElideLeft
                }

                Item {
                    id: expandButton

                    width: root.expandable ? 32 : 0
                    height: 24

                    Text {
                        anchors.centerIn: parent
                        visible: root.expandable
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
                        enabled: root.expandable
                        hoverEnabled: root.expandable
                        cursorShape: root.expandable ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.expandRequested(!root.expanded)
                    }
                }
            }

            Item {
                width: parent.width
                height: 26

                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    height: 4
                    radius: 2
                    color: Colors.backgroundAlt2
                }

                Rectangle {
                    anchors {
                        left: parent.left
                        verticalCenter: parent.verticalCenter
                    }
                    width: parent.width * Math.max(0, Math.min(1, root.value))
                    height: 4
                    radius: 2
                    color: root.fillColor

                    Behavior on width {
                        enabled: !root.dragging
                        NumberAnimation {
                            duration: 100
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                Rectangle {
                    visible: root.referenceValue > 0 && root.referenceValue < 1
                    x: Math.round(parent.width * root.referenceValue) - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 2
                    height: 10
                    radius: 1
                    color: Colors.foreground
                    opacity: 0.45
                }

                Rectangle {
                    x: Math.min(
                        parent.width - width,
                        Math.max(0, parent.width * Math.max(0, Math.min(1, root.value)) - width / 2)
                    )
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.dragging ? 16 : sliderMouse.containsMouse ? 14 : 12
                    height: width
                    radius: width / 2
                    color: Colors.foreground
                    border.width: 1
                    border.color: Colors.background

                    Behavior on width {
                        NumberAnimation {
                            duration: 90
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on x {
                        enabled: !root.dragging
                        NumberAnimation {
                            duration: 100
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                MouseArea {
                    id: sliderMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor

                    function fractionAt(mouseX) {
                        return Math.max(0, Math.min(1, mouseX / width));
                    }

                    onPressed: event => root.pressed(fractionAt(event.x))
                    onPositionChanged: event => {
                        if (pressed)
                            root.dragged(fractionAt(event.x));
                    }
                    onReleased: root.released()
                    onWheel: event => root.wheeled(event.angleDelta.y)
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -3
                    radius: 7
                    color: "transparent"
                    border.width: root.activeFocus ? 1 : 0
                    border.color: Colors.foreground
                    opacity: 0.65
                }
            }
        }
    }
}
