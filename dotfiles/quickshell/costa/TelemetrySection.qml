import QtQuick

Item {
    id: root

    property string icon: ""
    property color iconColor: Colors.foregroundDim
    property string title: ""
    property string subtitle: ""

    implicitWidth: parent ? parent.width : 320
    implicitHeight: Math.max(headerRow.height, actionRow.height)

    property alias action: actionRow.data

    Row {
        id: headerRow

        width: parent.width - actionRow.width
        spacing: 8

        Text {
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.icon
            color: root.iconColor
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 15
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1

            Text {
                text: root.title
                color: Colors.foregroundDim
                font.pixelSize: 10
                font.weight: Font.Medium
                font.letterSpacing: 0.5
            }

            Text {
                visible: root.subtitle !== ""
                text: root.subtitle
                color: Colors.foreground
                font.pixelSize: 11
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                width: parent.width
            }
        }
    }

    Row {
        id: actionRow

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
    }
}
