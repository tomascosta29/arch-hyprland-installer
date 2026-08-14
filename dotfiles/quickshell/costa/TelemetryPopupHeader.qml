import QtQuick

Row {
    id: root

    required property var popup

    width: parent.width
    spacing: 12

    Rectangle {
        width: 38
        height: 38
        anchors.verticalCenter: parent.verticalCenter
        radius: 19
        color: Qt.rgba(Colors.cyan.r, Colors.cyan.g, Colors.cyan.b, 0.14)

        Text {
            anchors.centerIn: parent
            text: "󰘚"
            color: Colors.cyan
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 19
        }
    }

    Column {
        width: parent.width - 50 - refreshAction.width - 8
        spacing: 2
        anchors.verticalCenter: parent.verticalCenter

        Text {
            text: popup.dash.hostname || "System"
            color: Colors.foreground
            font.pixelSize: 15
            font.weight: Font.DemiBold
        }

        Text {
            width: parent.width
            text: Format.shortCpuModel(popup.dash.cpu_model)
            color: Colors.foregroundDim
            font.pixelSize: 10
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: "Linux " + (popup.dash.kernel || "—") + " · " + (popup.dash.cores || 0) + " threads · up " + Format.formatUptime(popup.dash.uptime_seconds)
            color: Colors.foregroundDim
            font.pixelSize: 10
            elide: Text.ElideRight
        }
    }

    Rectangle {
        id: refreshAction

        width: 30
        height: 30
        anchors.verticalCenter: parent.verticalCenter
        radius: 15
        color: refreshMouse.pressed
            ? Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.12)
            : refreshMouse.containsMouse
              ? Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.06)
              : "transparent"

        Text {
            anchors.centerIn: parent
            text: TelemetryDashboard.loading ? "󰖉" : "󰑐"
            color: Colors.foregroundDim
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 15

            RotationAnimation on rotation {
                running: TelemetryDashboard.loading
                from: 0
                to: 360
                duration: 900
                loops: Animation.Infinite
            }
        }

        MouseArea {
            id: refreshMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: popup.refresh()
        }
    }
}
