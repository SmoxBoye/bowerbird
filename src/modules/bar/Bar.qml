import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.services

PanelWindow {
    id: root

    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(root.screen)
    readonly property string monitorName: monitor ? monitor.name : (root.screen ? root.screen.name : "")
    readonly property real uiScale: Theme.scaleForScreen(root.screen, root.monitorName)

    readonly property bool isBottom: Config.bar.position === "bottom"
    readonly property bool compactMode: width > 0 && width < Config.bar.compactWidth
    property bool _layoutReady: false

    Component.onCompleted: Qt.callLater(() => root._layoutReady = true)

    anchors {
        top: !isBottom
        bottom: isBottom
        left: true
        right: true
    }

    implicitHeight: Math.round(Theme.barHeight * uiScale)
    color: "transparent"

    IdleInhibitor {
        enabled: ShellState.caffeineActive && !ShellState.locked
        window: root
    }

    Item {
        id: barContent

        readonly property int gap: Math.round(Theme.spacing * root.uiScale)
        readonly property real leftOccupied: leftRow.width
            + (root.compactMode && utilityCluster.width > 0 ? gap + utilityCluster.width : 0)
        readonly property real rightOccupied: rightRow.width
            + (!root.compactMode && utilityCluster.width > 0 ? gap + utilityCluster.width : 0)

        anchors {
            fill: parent
            margins: Math.round(Theme.barMargin * root.uiScale)
        }

        RowLayout {
            id: leftRow
            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
            }
            spacing: barContent.gap

            MenuButton {
                uiScale: root.uiScale
            }
        }

        RowLayout {
            id: utilityCluster
            anchors {
                right: rightRow.left
                rightMargin: barContent.gap
                verticalCenter: parent.verticalCenter
            }
            spacing: barContent.gap

            states: [
                State {
                    name: "compactLeft"
                    when: root.compactMode
                    AnchorChanges {
                        target: utilityCluster
                        anchors.right: undefined
                        anchors.left: leftRow.right
                    }
                    PropertyChanges {
                        target: utilityCluster
                        anchors.rightMargin: 0
                        anchors.leftMargin: barContent.gap
                    }
                }
            ]

            KiwiPill {
                uiScale: root.uiScale
            }

            InputMethodPill {
                uiScale: root.uiScale
            }

            PrivacyPill {
                panelWindow: root
                uiScale: root.uiScale
            }

            SystemTrayPill {
                panelWindow: root
                uiScale: root.uiScale
            }

            NetworkPill {
                uiScale: root.uiScale
            }
        }

        WorkspacePill {
            id: workspacePill

            readonly property real availableWidth: Math.max(
                Math.round(40 * root.uiScale),
                barContent.width - barContent.leftOccupied - barContent.rightOccupied - barContent.gap * 2
            )
            readonly property real idealCenterX: (barContent.width - width) / 2
            readonly property real minX: barContent.leftOccupied + barContent.gap
            readonly property real maxX: Math.max(minX, barContent.width - barContent.rightOccupied - barContent.gap - width)

            uiScale: root.uiScale
            width: barContent.width > 0 ? Math.min(implicitWidth, availableWidth) : implicitWidth
            x: Math.round(Math.max(minX, Math.min(idealCenterX, maxX)))
            anchors.verticalCenter: parent.verticalCenter

            Behavior on x {
                enabled: root._layoutReady && barContent.width > 0
                NumberAnimation {
                    duration: Theme.animFast
                    easing.type: Theme.animEasing
                }
            }
        }

        RowLayout {
            id: rightRow
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            spacing: barContent.gap

            StatusCluster {
                panelWindow: root
                uiScale: root.uiScale
            }
        }
    }
}
