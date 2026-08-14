import QtQuick

Item {
    id: root

    property bool expanded: false
    property int topPadding: 12

    default property alias content: body.data

    implicitWidth: parent ? parent.width : 320
    height: root.expanded ? body.implicitHeight + root.topPadding : 0
    clip: true

    Behavior on height {
        NumberAnimation {
            duration: 200
            easing.type: Easing.OutCubic
        }
    }

    Column {
        id: body

        width: parent.width
        topPadding: root.topPadding
        spacing: 8
    }
}
