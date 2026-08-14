import QtQuick

Item {
    id: root

    property string icon
    property color iconColor: Colors.accent
    property string label
    property string valueText
    property bool expandable: false
    property bool expanded: false
    property bool rowClickable: false
    property bool iconClickable: false

    signal expandRequested(bool value)
    signal rowClicked()
    signal iconClicked()

    implicitHeight: 40
    implicitWidth: parent ? parent.width : 320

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
            // icon(32) + spacing(12) + [spacing(12) + chevron(32) when expandable]
            width: parent.width - 44 - (root.expandable ? 44 : 0)
            spacing: 3
            anchors.verticalCenter: parent.verticalCenter

            Text {
                width: parent.width
                text: root.label
                color: Colors.foreground
                font.pixelSize: 13
                font.weight: Font.Medium
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                text: root.valueText
                color: Colors.foregroundDim
                font.pixelSize: 12
                elide: Text.ElideRight
            }
        }

        Item {
            width: root.expandable ? 32 : 0
            height: 32
            anchors.verticalCenter: parent.verticalCenter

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

    MouseArea {
        anchors {
            fill: parent
            rightMargin: root.expandable ? 32 : 0
        }
        enabled: root.rowClickable
        hoverEnabled: root.rowClickable
        cursorShape: root.rowClickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.rowClicked()
    }
}
