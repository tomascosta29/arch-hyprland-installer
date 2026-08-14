import Quickshell
import Quickshell.Hyprland
import QtQuick

PopupWindow {
    id: root

    property Item anchorItem
    property int focusIndex: 0

    readonly property int iconSlot: 26
    readonly property int actionSize: 82
    readonly property int columns: 3

    visible: false
    implicitWidth: 288
    implicitHeight: content.implicitHeight
    color: "transparent"

    property string pendingAction: ""

    readonly property var actions: [
        {
            id: "lock",
            label: "Lock",
            icon: "󰌾",
            confirm: false,
            danger: false
        },
        {
            id: "suspend",
            label: "Suspend",
            icon: "󰒲",
            confirm: false,
            danger: false
        },
        {
            id: "logout",
            label: "Log Out",
            icon: "󰍃",
            confirm: true,
            danger: false
        },
        {
            id: "reboot",
            label: "Reboot",
            icon: "󰑐",
            confirm: true,
            danger: true
        },
        {
            id: "shutdown",
            label: "Shutdown",
            icon: "󰐥",
            confirm: true,
            danger: true
        }
    ]

    anchor.item: root.anchorItem
    anchor.edges: Edges.Bottom | Edges.Right
    anchor.gravity: Edges.Bottom | Edges.Right
    anchor.margins.top: 8
    anchor.adjustment: PopupAdjustment.FlipY | PopupAdjustment.SlideX | PopupAdjustment.SlideY

    function open() {
        if (!root.anchorItem)
            return;
        root.pendingAction = "";
        root.focusIndex = 0;
        root.anchor.updateAnchor();
        root.visible = true;
        focusGrab.active = true;
        keyboardScope.forceActiveFocus();
    }

    function close() {
        root.visible = false;
        root.pendingAction = "";
        focusGrab.active = false;
    }

    function toggle() {
        if (root.visible)
            root.close();
        else
            root.open();
    }

    function actionLabel(action) {
        if (root.pendingAction === action.id)
            return "Confirm";
        return action.label;
    }

    function commandFor(action) {
        switch (action.id) {
        case "lock":
            return ["loginctl", "lock-session"];
        case "suspend":
            return ["systemctl", "suspend"];
        case "logout": {
            const session = Quickshell.env("XDG_SESSION_ID");
            if (session)
                return ["loginctl", "terminate-session", session];
            return ["hyprctl", "dispatch", "exit"];
        }
        case "reboot":
            return ["systemctl", "reboot"];
        case "shutdown":
            return ["systemctl", "poweroff"];
        default:
            return [];
        }
    }

    function trigger(action) {
        if (action.confirm) {
            if (root.pendingAction !== action.id) {
                root.pendingAction = action.id;
                confirmTimer.restart();
                return;
            }
        }

        root.pendingAction = "";
        root.close();
        const command = root.commandFor(action);
        if (command.length > 0)
            Quickshell.execDetached(command);
    }

    function triggerFocused() {
        if (root.focusIndex < 0 || root.focusIndex >= root.actions.length)
            return;
        root.trigger(root.actions[root.focusIndex]);
    }

    function moveFocus(delta) {
        const count = root.actions.length;
        root.focusIndex = (root.focusIndex + delta + count * 8) % count;
        if (root.pendingAction !== "" && root.pendingAction !== root.actions[root.focusIndex].id)
            root.pendingAction = "";
    }

    function moveFocusVertical(direction) {
        const next = root.focusIndex + direction * root.columns;
        if (next >= 0 && next < root.actions.length)
            root.focusIndex = next;
        else if (direction < 0)
            root.focusIndex = root.focusIndex % root.columns;
        else
            root.focusIndex = Math.min(root.actions.length - 1, root.focusIndex);
        if (root.pendingAction !== "" && root.pendingAction !== root.actions[root.focusIndex].id)
            root.pendingAction = "";
    }

    function handleKey(event) {
        switch (event.key) {
        case Qt.Key_Escape:
            if (root.pendingAction !== "")
                root.pendingAction = "";
            else
                root.close();
            event.accepted = true;
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            root.triggerFocused();
            event.accepted = true;
            break;
        case Qt.Key_Left:
        case Qt.Key_H:
            root.moveFocus(-1);
            event.accepted = true;
            break;
        case Qt.Key_Right:
        case Qt.Key_L:
            root.moveFocus(1);
            event.accepted = true;
            break;
        case Qt.Key_Up:
        case Qt.Key_K:
            root.moveFocusVertical(-1);
            event.accepted = true;
            break;
        case Qt.Key_Down:
        case Qt.Key_J:
            root.moveFocusVertical(1);
            event.accepted = true;
            break;
        case Qt.Key_1:
        case Qt.Key_2:
        case Qt.Key_3:
        case Qt.Key_4:
        case Qt.Key_5: {
            const index = event.key - Qt.Key_1;
            if (index < root.actions.length) {
                root.focusIndex = index;
                root.triggerFocused();
            }
            event.accepted = true;
            break;
        }
        }
    }

    onVisibleChanged: {
        if (!root.visible) {
            root.pendingAction = "";
            focusGrab.active = false;
        } else {
            keyboardScope.forceActiveFocus();
        }
    }

    Timer {
        id: confirmTimer

        interval: 4000
        onTriggered: root.pendingAction = ""
    }

    HyprlandFocusGrab {
        id: focusGrab

        windows: [root]

        onCleared: root.visible = false
    }

    Rectangle {
        id: content

        width: parent.width
        implicitHeight: body.implicitHeight + 24
        radius: Colors.pillRadius
        color: Qt.rgba(Colors.background.r, Colors.background.g, Colors.background.b, 0.94)
        border.width: 1
        border.color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.10)

        Rectangle {
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                leftMargin: Colors.pillRadius
                rightMargin: Colors.pillRadius
            }
            height: 1
            color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.07)
        }

        FocusScope {
            id: keyboardScope

            anchors.fill: parent
            focus: root.visible

            Keys.onPressed: event => root.handleKey(event)
        }

        Column {
            id: body

            anchors {
                fill: parent
                margins: 12
            }
            spacing: 12

            Row {
                width: parent.width
                spacing: 10

                Item {
                    width: root.iconSlot
                    height: root.iconSlot
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        anchors.centerIn: parent
                        width: root.iconSlot
                        horizontalAlignment: Text.AlignHCenter
                        text: "󰐥"
                        color: Colors.red
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 20
                    }
                }

                Column {
                    width: parent.width - root.iconSlot - parent.spacing
                    spacing: 2
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        text: "Power"
                        color: Colors.foreground
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }

                    Text {
                        width: parent.width
                        text: "Session controls"
                        color: Colors.foregroundDim
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }
            }

            Grid {
                width: parent.width
                columns: root.columns
                columnSpacing: 8
                rowSpacing: 8

                Repeater {
                    model: root.actions

                    Item {
                        required property var modelData
                        required property int index

                        width: (parent.width - parent.columnSpacing * 2) / 3
                        height: root.actionSize

                        readonly property bool focused: root.focusIndex === index
                        readonly property bool pending: root.pendingAction === modelData.id
                        readonly property bool hot: actionMouse.containsMouse || focused

                        Rectangle {
                            id: actionBody

                            anchors.fill: parent
                            radius: 12
                            color: hot
                                ? (modelData.danger || pending
                                    ? Qt.rgba(Colors.red.r, Colors.red.g, Colors.red.b, 0.16)
                                    : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.10))
                                : pending
                                    ? Qt.rgba(Colors.red.r, Colors.red.g, Colors.red.b, 0.12)
                                    : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.04)
                            border.width: focused || pending ? 1 : 1
                            border.color: focused
                                ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.55)
                                : pending
                                    ? Qt.rgba(Colors.red.r, Colors.red.g, Colors.red.b, 0.35)
                                    : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.06)

                            Behavior on color {
                                ColorAnimation {
                                    duration: 100
                                }
                            }
                            Behavior on border.color {
                                ColorAnimation {
                                    duration: 100
                                }
                            }
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.icon
                                color: modelData.danger || pending ? Colors.red : Colors.foreground
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 22
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: root.actionSize - 10
                                horizontalAlignment: Text.AlignHCenter
                                text: root.actionLabel(modelData)
                                color: modelData.danger || pending ? Colors.red : Colors.foregroundDim
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                        }

                        Text {
                            anchors {
                                top: parent.top
                                right: parent.right
                                margins: 6
                            }
                            text: String(index + 1)
                            color: focused ? Colors.accent : Colors.foregroundDim
                            opacity: 0.7
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 9
                        }

                        MouseArea {
                            id: actionMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.focusIndex = index;
                                root.trigger(modelData);
                            }
                            onEntered: root.focusIndex = index
                        }
                    }
                }
            }

            Text {
                width: parent.width
                text: root.pendingAction !== ""
                    ? "Enter again to confirm · Esc cancels"
                    : "←→↑↓ or hjkl · Enter · Esc · 1–5"
                color: root.pendingAction !== "" ? Colors.red : Colors.foregroundDim
                font.pixelSize: 10
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
}
