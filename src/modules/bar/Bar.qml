import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.config

PanelWindow {
    id: root

    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(root.screen)
    readonly property string monitorName: monitor ? monitor.name : (root.screen ? root.screen.name : "")
    readonly property real uiScale: Theme.scaleForScreen(root.screen, root.monitorName)

    readonly property bool isBottom: Config.bar.position === "bottom"

    anchors {
        top: !isBottom
        bottom: isBottom
        left: true
        right: true
    }

    implicitHeight: Math.round(Theme.barHeight * uiScale)
    color: "transparent"

    Item {
        anchors {
            fill: parent
            margins: Math.round(Theme.barMargin * root.uiScale)
        }

        RowLayout {
            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
            }
            spacing: Math.round(Theme.spacing * root.uiScale)

            MenuButton {
                uiScale: root.uiScale
            }
        }

        WorkspacePill {
            anchors.centerIn: parent
            uiScale: root.uiScale
        }

        RowLayout {
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            spacing: Math.round(Theme.spacing * root.uiScale)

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

            NotificationsPill {
                uiScale: root.uiScale
            }

            SystemTrayPill {
                panelWindow: root
                uiScale: root.uiScale
            }

            StatusCluster {
                uiScale: root.uiScale
            }
        }
    }
}
