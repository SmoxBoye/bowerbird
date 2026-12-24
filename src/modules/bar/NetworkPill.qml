import QtQuick
import qs.config
import qs.services
import qs.components

Pill {
    id: root

    visible: Config.bar.showNetwork
        && (Network.hasWifi || Network.hasWired || Network.hasBluetooth || Network.vpnActive)
    interactive: true
    rightClickable: true
    highlighted: ShellState.networkOpen
    highlightColor: Theme.surface

    onClicked: ShellState.toggleNetwork("auto")
    onRightClicked: ShellState.toggleNotifications()

    Row {
        spacing: Math.round(7 * root.uiScale)

        // Wi-Fi / Ethernet status icon
        Text {
            visible: Network.hasWifi || Network.hasWired
            anchors.verticalCenter: parent.verticalCenter
            text: Network.barNetworkIcon
            color: (Network.wiredConnected || Network.wifiConnected)
                ? (Network.limitedConnectivity ? Theme.yellow : Theme.blue)
                : Theme.muted
            font {
                family: Theme.fontFamily
                pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
            }

            Behavior on color {
                ColorAnimation { duration: Theme.animNormal }
            }
        }

        // Active VPN shield badge
        Text {
            visible: Network.vpnActive
            anchors.verticalCenter: parent.verticalCenter
            text: "󰖂"
            color: Theme.green
            font {
                family: Theme.fontFamily
                pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
            }
        }

        // Bluetooth status icon
        Text {
            visible: Network.hasBluetooth
            anchors.verticalCenter: parent.verticalCenter
            text: Network.barBluetoothIcon
            color: !Network.bluetoothEnabled
                ? Theme.muted
                : (Network.bluetoothConnectedCount > 0 ? Theme.accent : Theme.fg)
            font {
                family: Theme.fontFamily
                pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
            }

            Behavior on color {
                ColorAnimation { duration: Theme.animNormal }
            }
        }
    }
}
