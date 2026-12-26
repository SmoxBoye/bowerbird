import QtQuick
import qs.config
import qs.services

Row {
    id: root

    property real uiScale: 1.0

    spacing: Math.round(8 * uiScale)

    // Unread notification count badge (privacy-safe: count only, zero preview)
    Rectangle {
        visible: Config.lock.showNotificationsBadge && Config.modules.notifications && Notifications.unreadCount > 0
        width: notifBadgeRow.implicitWidth + Math.round(24 * root.uiScale)
        height: Math.round(34 * root.uiScale)
        radius: Math.round(Theme.radius * root.uiScale)
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.80)
        border.width: 1
        border.color: Notifications.hasUnreadCritical ? Theme.red : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.6)

        Row {
            id: notifBadgeRow
            anchors.centerIn: parent
            spacing: Math.round(7 * root.uiScale)

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Notifications.dnd ? "󰂛" : "󰂚"
                color: Notifications.hasUnreadCritical ? Theme.red : (Notifications.dnd ? Theme.yellow : Theme.accent)
                font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale) }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Notifications.unreadCount
                color: Theme.fg
                font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * root.uiScale); bold: true }
            }
        }
    }

    // Network / VPN / Bluetooth indicator pill
    Rectangle {
        visible: Network.hasWifi || Network.hasWired || Network.hasBluetooth || Network.vpnActive
        width: netBadgeRow.implicitWidth + Math.round(24 * root.uiScale)
        height: Math.round(34 * root.uiScale)
        radius: Math.round(Theme.radius * root.uiScale)
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.80)
        border.width: 1
        border.color: Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.55)

        Row {
            id: netBadgeRow
            anchors.centerIn: parent
            spacing: Math.round(9 * root.uiScale)

            Text {
                visible: Network.hasWifi || Network.hasWired
                anchors.verticalCenter: parent.verticalCenter
                text: Network.barNetworkIcon
                color: (Network.wiredConnected || Network.wifiConnected)
                    ? (Network.limitedConnectivity ? Theme.yellow : Theme.blue)
                    : Theme.muted
                font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale) }
            }

            Text {
                visible: Network.vpnActive
                anchors.verticalCenter: parent.verticalCenter
                text: "󰖂"
                color: Theme.green
                font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale) }
            }

            Text {
                visible: Network.hasBluetooth && Network.bluetoothConnectedCount > 0
                anchors.verticalCenter: parent.verticalCenter
                text: "󰂱"
                color: Theme.accent
                font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale) }
            }
        }
    }

    // Mouse battery pill (shown when connected)
    Rectangle {
        visible: Config.stats.showMouseBattery && Power.hasMouse
        width: mouseBadgeRow.implicitWidth + Math.round(24 * root.uiScale)
        height: Math.round(34 * root.uiScale)
        radius: Math.round(Theme.radius * root.uiScale)
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.80)
        border.width: 1
        border.color: Power.mouseLow ? Theme.red : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.55)

        Row {
            id: mouseBadgeRow
            anchors.centerIn: parent
            spacing: Math.round(7 * root.uiScale)

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "󰍽"
                color: Power.mouseLow ? Theme.red : (Power.mouseCharging ? Theme.green : Theme.yellow)
                font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale) }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Power.mouseLabel
                color: Power.mouseLow ? Theme.red : Theme.fg
                font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * root.uiScale); bold: true }
            }
        }
    }

    // Headset battery pill (shown when connected)
    Rectangle {
        visible: Config.stats.showHeadsetBattery && Power.hasHeadset && (Power.headsetPercent >= 0 || Power.headsetCharging)
        width: headsetBadgeRow.implicitWidth + Math.round(24 * root.uiScale)
        height: Math.round(34 * root.uiScale)
        radius: Math.round(Theme.radius * root.uiScale)
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.80)
        border.width: 1
        border.color: Power.headsetLow ? Theme.red : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.55)

        Row {
            id: headsetBadgeRow
            anchors.centerIn: parent
            spacing: Math.round(7 * root.uiScale)

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "󰋋"
                color: Power.headsetLow ? Theme.red : (Power.headsetCharging ? Theme.green : Theme.yellow)
                font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale) }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Power.headsetLabel
                color: Power.headsetLow ? Theme.red : Theme.fg
                font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * root.uiScale); bold: true }
            }
        }
    }

    // Laptop battery pill (shown when present)
    Rectangle {
        visible: Config.stats.showLaptopBattery && Power.hasLaptopBattery
        width: batBadgeRow.implicitWidth + Math.round(24 * root.uiScale)
        height: Math.round(34 * root.uiScale)
        radius: Math.round(Theme.radius * root.uiScale)
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.80)
        border.width: 1
        border.color: Power.laptopLow
            ? Theme.red
            : ((Power.laptopCharging || Power.laptopFull) ? Theme.green : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.55))

        Row {
            id: batBadgeRow
            anchors.centerIn: parent
            spacing: Math.round(7 * root.uiScale)

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Power.laptopIcon
                color: Power.laptopLow
                    ? Theme.red
                    : ((Power.laptopCharging || Power.laptopFull) ? Theme.green : (Power.laptopPercent <= 35 ? Theme.yellow : Theme.blue))
                font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale) }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Power.laptopLabel
                color: Power.laptopLow ? Theme.red : ((Power.laptopCharging || Power.laptopFull) ? Theme.green : Theme.fg)
                font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * root.uiScale); bold: true }
            }
        }
    }
}
