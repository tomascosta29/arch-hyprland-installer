import QtQuick

Rectangle {
    id: root

    property string icon: ""
    property color iconColor: Colors.accent
    property string title: ""
    property string headline: ""
    property string subtitle: ""
    property real usageRatio: -1
    property color usageColor: Colors.accent
    property string usageLabel: "Usage"
    property string usageValue: ""

    radius: 12
    color: Colors.backgroundAlt1
    border.width: 1
    border.color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.06)
    implicitWidth: 176
    implicitHeight: body.implicitHeight + 24

    Column {
        id: body

        anchors {
            fill: parent
            margins: 12
        }
        spacing: 8

        Row {
            width: parent.width
            spacing: 8

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.icon
                color: root.iconColor
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 16
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.title
                color: Colors.foregroundDim
                font.pixelSize: 10
                font.weight: Font.Medium
                font.letterSpacing: 0.4
            }
        }

        Text {
            width: parent.width
            text: root.headline
            color: Colors.foreground
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 18
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            visible: root.subtitle !== ""
            text: root.subtitle
            color: Colors.foregroundDim
            font.pixelSize: 10
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }

        TelemetryUsageBar {
            width: parent.width
            visible: root.usageRatio >= 0
            label: root.usageLabel
            value: root.usageValue
            ratio: root.usageRatio
            barColor: root.usageColor
        }
    }
}
