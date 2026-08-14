import QtQuick
import QtQuick.Controls

ToolTip {
    id: root

    required property Item hoverTarget
    property string label: ""

    delay: 420
    timeout: 3500
    visible: root.label !== "" && root.hoverTarget && root.hoverTarget.containsMouse
    text: root.label

    contentItem: Text {
        text: root.text
        color: Colors.foreground
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: 11
        font.weight: Font.Medium
    }

    background: Rectangle {
        radius: 8
        color: Qt.rgba(Colors.background.r, Colors.background.g, Colors.background.b, 0.96)
        border.width: 1
        border.color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.12)
    }
}
