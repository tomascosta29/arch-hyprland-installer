import QtQuick

Item {
    id: root

    property string icon
    property string title
    property string subtitle
    property bool active
    property color accentColor: Colors.accent

    signal triggered()
    signal contextTriggered()

    implicitHeight: 68

    Rectangle {
        anchors.fill: parent
        radius: 14
        color: tileMouse.containsMouse
            ? (root.active
                ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.14)
                : Colors.backgroundAlt2)
            : root.active
                ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.10)
                : Colors.backgroundAlt1

        Behavior on color {
            ColorAnimation {
                duration: 140
            }
        }
    }

    Rectangle {
        anchors {
            left: parent.left
            verticalCenter: parent.verticalCenter
        }
        width: 3
        height: parent.height * 0.42
        radius: 2
        visible: root.active
        color: root.accentColor

        Behavior on visible {
            NumberAnimation {
                duration: 120
            }
        }
    }

    Row {
        anchors {
            fill: parent
            leftMargin: 14
            rightMargin: 14
        }
        spacing: 12

        Rectangle {
            width: 38
            height: 38
            anchors.verticalCenter: parent.verticalCenter
            radius: 19
            color: root.active
                ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.16)
                : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.05)

            Text {
                anchors.centerIn: parent
                text: root.icon
                color: root.active ? root.accentColor : Colors.foreground
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 18
            }
        }

        Column {
            width: parent.width - 50
            spacing: 3
            anchors.verticalCenter: parent.verticalCenter

            Text {
                width: parent.width
                text: root.title
                color: Colors.foreground
                font.pixelSize: 12
                font.weight: Font.Medium
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                text: root.subtitle
                color: root.active ? root.accentColor : Colors.foregroundDim
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }
    }

    MouseArea {
        id: tileMouse

        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: event => {
            if (event.button === Qt.RightButton)
                root.contextTriggered();
            else
                root.triggered();
        }
    }
}
