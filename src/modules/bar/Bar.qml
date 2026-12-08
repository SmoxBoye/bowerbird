import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.config

PanelWindow {
    id: root

    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(root.screen)
    readonly property string monitorName: monitor ? monitor.name : (root.screen ? root.screen.name : "")

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: Theme.barHeight
    color: "transparent"

    Item {
        anchors {
            fill: parent
            margins: Theme.barMargin
        }

        RowLayout {
            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
            }
            spacing: Theme.spacing

            MenuButton {}
        }

        WorkspacePill {
            anchors.centerIn: parent
            monitor: root.monitor
            screenName: root.monitorName
        }

        RowLayout {
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            spacing: Theme.spacing

            SystemTrayPill {
                panelWindow: root
            }

            StatusCluster {}
        }
    }
}
