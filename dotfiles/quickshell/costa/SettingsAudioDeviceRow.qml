import QtQuick

Item {
    id: root

    property var node
    property bool selected
    property color accentColor: Colors.accent
    property string deviceIcon: "󰓃"

    signal activated()

    implicitHeight: 40
    implicitWidth: parent ? parent.width : 280

    Rectangle {
        anchors.fill: parent
        radius: 10
        color: rowMouse.containsMouse
            ? (root.selected
                ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.14)
                : Colors.backgroundAlt2)
            : root.selected
                ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.10)
                : "transparent"

        Behavior on color {
            ColorAnimation {
                duration: 120
            }
        }
    }

    Row {
        anchors {
            fill: parent
            leftMargin: 10
            rightMargin: 10
        }
        spacing: 10

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: 18
            horizontalAlignment: Text.AlignHCenter
            text: root.deviceIcon
            color: root.selected ? root.accentColor : Colors.foregroundDim
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 14
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - checkmark.width - 28
            text: root.node
                ? (root.node.description || root.node.nickname || root.node.name || "Unknown device")
                : "Unknown device"
            color: root.selected ? Colors.foreground : Colors.foregroundDim
            font.pixelSize: 11
            font.weight: root.selected ? Font.Medium : Font.Normal
            elide: Text.ElideRight
        }

        Text {
            id: checkmark

            anchors.verticalCenter: parent.verticalCenter
            visible: root.selected
            text: "󰄬"
            color: root.accentColor
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 14
        }
    }

    MouseArea {
        id: rowMouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }
}
