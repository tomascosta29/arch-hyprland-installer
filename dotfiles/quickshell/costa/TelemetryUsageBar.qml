import QtQuick

Item {
    id: root

    property string label: ""
    property string value: ""
    property real ratio: 0
    property color barColor: Colors.accent

    implicitWidth: 160
    implicitHeight: labelRow.height + 6 + track.height

    Row {
        id: labelRow

        width: parent.width
        spacing: 8

        Text {
            width: parent.width - valueLabel.implicitWidth - parent.spacing
            text: root.label
            color: Colors.foregroundDim
            font.pixelSize: 10
            font.weight: Font.Medium
            elide: Text.ElideRight
        }

        Text {
            id: valueLabel

            text: root.value
            color: Colors.foreground
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 10
            font.weight: Font.DemiBold
        }
    }

    Rectangle {
        id: track

        anchors.top: labelRow.bottom
        anchors.topMargin: 6
        width: parent.width
        height: 5
        radius: 2.5
        color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.08)

        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, root.ratio))
            height: parent.height
            radius: parent.radius
            color: root.barColor

            Behavior on width {
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}
