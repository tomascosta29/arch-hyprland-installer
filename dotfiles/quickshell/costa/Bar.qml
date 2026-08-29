import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import QtQuick

Item {
    id: root

    required property var modelData
    required property var persistentState
    readonly property bool primary: Profile.isPrimary(modelData.name)
    readonly property string costa: Quickshell.env("HOME") + "/.local/bin/costa-utils"
    readonly property bool caffeine: persistentState.caffeine

    width: modelData.width - Colors.barSideMargin * 2
    height: Colors.barHeight

    IdleInhibitor {
        enabled: root.primary && root.caffeine
        window: QsWindow.window
    }

    Rectangle {
        id: body

        anchors.fill: parent
        radius: Colors.pillRadius
        border.width: 1
        border.color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.08)
        color: Qt.rgba(Colors.background.r, Colors.background.g, Colors.background.b, 0.85)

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

        Row {
            anchors {
                left: parent.left
                leftMargin: 7
                verticalCenter: parent.verticalCenter
            }
            spacing: 9

            BarAction {
                visible: root.primary
                implicitWidth: 36
                icon: "󰣇"
                iconSize: 25
                iconVerticalOffset: 3
                iconColor: Colors.accent
                tooltip: "Open application launcher"
                onTriggered: Quickshell.execDetached([root.costa, "--app-menu"])
            }

            WorkspacePill {
                ids: root.primary ? [1, 2, 3, 4] : [5, 6, 7, 8]
            }
        }

        Loader {
            anchors.centerIn: parent
            sourceComponent: root.primary ? centerStageComponent : secondaryCenterComponent
        }

        Loader {
            anchors {
                right: parent.right
                rightMargin: 7
                verticalCenter: parent.verticalCenter
            }
            sourceComponent: root.primary ? sessionComponent : adaptiveTelemetryComponent
        }
    }

    Component {
        id: centerStageComponent

        CenterStage {}
    }

    Component {
        id: secondaryCenterComponent

        SecondaryCenter {
            screenName: root.modelData.name
        }
    }

    Component {
        id: sessionComponent

        Item {
            implicitWidth: sessionBody.implicitWidth
            implicitHeight: sessionBody.implicitHeight

            Rectangle {
                id: sessionBody

                anchors.fill: parent
                implicitWidth: sessionRow.implicitWidth + 14
                implicitHeight: 36
                radius: height / 2
                color: Qt.rgba(Colors.softBlue.r, Colors.softBlue.g, Colors.softBlue.b, 0.15)

            Row {
                id: sessionRow

                anchors.centerIn: parent
                spacing: 2

                Row {
                    id: trayGroup

                    visible: SystemTray.items.values.length > 0
                    spacing: 2

                    Repeater {
                        model: SystemTray.items

                        Item {
                            id: trayItem

                            required property var modelData
                            width: 36
                            height: 36

                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: trayMouse.containsMouse ? Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.09) : "transparent"

                                Behavior on color {
                                    ColorAnimation {
                                        duration: 100
                                    }
                                }
                            }

                            Image {
                                anchors.centerIn: parent
                                width: 18
                                height: 18
                                source: trayItem.modelData.icon
                                sourceSize.width: 18
                                sourceSize.height: 18
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                asynchronous: true
                            }

                            MouseArea {
                                id: trayMouse

                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                hoverEnabled: true

                                onClicked: event => {
                                    if (event.button === Qt.LeftButton) {
                                        trayItem.modelData.activate();
                                    } else if (event.button === Qt.MiddleButton) {
                                        trayItem.modelData.secondaryActivate();
                                    } else if (trayItem.modelData.hasMenu) {
                                        const point = QsWindow.mapFromItem(trayItem, trayItem.width / 2, trayItem.height);
                                        trayItem.modelData.display(QsWindow.window, point.x, point.y);
                                    }
                                }
                                onWheel: event => trayItem.modelData.scroll(event.angleDelta.y, false)
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: trayGroup.visible
                    width: trayGroup.visible ? 1 : 0
                    height: 14
                    color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.14)
                }

                SessionStatus {
                    onOpenFocusRequested: {
                        settingsPopup.focusExpanded = true;
                        if (settingsPopup.visible)
                            settingsPopup.refreshState();
                        else
                            settingsPopup.open();
                    }
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 14
                    color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.14)
                }

                BarAction {
                    id: controlCenterAction

                    icon: "󰒓"
                    iconSize: 18
                    iconColor: settingsPopup.visible
                        ? Colors.accent
                        : root.caffeine ? Colors.yellow : Colors.foreground
                    active: settingsPopup.visible || root.caffeine
                    activeColor: settingsPopup.visible ? Colors.accent : Colors.yellow
                    bordered: true
                    tooltip: "Quick Settings · Right-click pavucontrol"
                    onTriggered: settingsPopup.toggle()
                    onContextTriggered: Quickshell.execDetached(["pavucontrol"])
                }
            }
            }

            PowerPopup {
                id: powerPopup

                anchorItem: controlCenterAction
            }

            SettingsPopup {
                id: settingsPopup

                anchorItem: controlCenterAction
                persistentState: root.persistentState
            }

            Connections {
                target: PowerBus

                function onToggleRequested() {
                    // Only the primary bar's control center owns the power menu;
                    // skip on secondary bars so every monitor's Connection doesn't
                    // fire a toggle per request.
                    if (root.primary)
                        powerPopup.toggle();
                }
            }
        }
    }

    Component {
        id: adaptiveTelemetryComponent

        AdaptiveTelemetry {
            screenName: root.modelData.name
        }
    }
}
