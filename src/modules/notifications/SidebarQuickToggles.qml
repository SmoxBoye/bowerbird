import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.config
import qs.services

ColumnLayout {
    id: root

    property real uiScale: 1.0

    signal networkRequested(string tab)

    spacing: Math.round(8 * uiScale)

    RowLayout {
        Layout.fillWidth: true
        spacing: Math.round(8 * root.uiScale)

        // Do Not Disturb
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.round(36 * root.uiScale)
            radius: Math.round(Theme.radius * root.uiScale)
            color: Notifications.dnd
                ? Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.16)
                : (dndHover.hovered ? Theme.muted : Theme.surface)
            border.width: Notifications.dnd ? 1 : 0
            border.color: Theme.yellow

            RowLayout {
                anchors.centerIn: parent
                spacing: Math.round(6 * root.uiScale)

                Text {
                    text: Notifications.dnd ? "󰂛" : "󰂚"
                    color: Notifications.dnd ? Theme.yellow : Theme.muted
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                    }
                }

                Text {
                    text: Notifications.dnd ? "DND On" : "DND"
                    color: Notifications.dnd ? Theme.yellow : Theme.fg
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        bold: true
                    }
                }
            }

            HoverHandler {
                id: dndHover
                cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
                acceptedButtons: Qt.LeftButton
                onTapped: Notifications.toggleDnd()
            }
        }

        // Notification Privacy Blur
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.round(36 * root.uiScale)
            radius: Math.round(Theme.radius * root.uiScale)
            color: Notifications.privacyBlurActive
                ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.16)
                : (blurHover.hovered ? Theme.muted : Theme.surface)
            border.width: Notifications.privacyBlurActive ? 1 : 0
            border.color: Theme.red

            RowLayout {
                anchors.centerIn: parent
                spacing: Math.round(6 * root.uiScale)

                Text {
                    text: Notifications.privacyBlurActive ? "󰗹" : "󰈈"
                    color: Notifications.privacyBlurActive ? Theme.red : Theme.muted
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                    }
                }

                Text {
                    text: Notifications.streamDetected
                        ? "Blur (Auto)"
                        : (Notifications.manualPrivacyBlur ? "Blur On" : "Blur")
                    color: Notifications.privacyBlurActive ? Theme.red : Theme.fg
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        bold: true
                    }
                }
            }

            HoverHandler {
                id: blurHover
                cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
                acceptedButtons: Qt.LeftButton
                onTapped: Notifications.toggleManualBlur()
            }
        }

        // Stream Shield Arm / Auto
        Rectangle {
            visible: Config.streamShield.enabled
            Layout.fillWidth: true
            implicitHeight: Math.round(36 * root.uiScale)
            radius: Math.round(Theme.radius * root.uiScale)
            color: StreamShield.active
                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                : (shieldToggleHover.hovered ? Theme.muted : Theme.surface)
            border.width: StreamShield.active ? 1 : 0
            border.color: Theme.accent

            RowLayout {
                anchors.centerIn: parent
                spacing: Math.round(6 * root.uiScale)

                Text {
                    text: "󰒃"
                    color: StreamShield.active ? Theme.accent : Theme.muted
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                    }
                }

                Text {
                    text: StreamShield.manualArmed
                        ? "Shield On"
                        : (StreamShield.active ? "Shield Auto" : "Shield")
                    color: StreamShield.active ? Theme.accent : Theme.fg
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        bold: true
                    }
                }
            }

            HoverHandler {
                id: shieldToggleHover
                cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
                acceptedButtons: Qt.LeftButton
                onTapped: StreamShield.toggleManualArmed()
            }
        }
    }

    // Connectivity split quick toggles: Wi-Fi, Bluetooth, VPN
    RowLayout {
        visible: Network.hasWifi || Network.hasBluetooth || Network.hasVpnSection
        Layout.fillWidth: true
        spacing: Math.round(8 * root.uiScale)

        // Wi-Fi toggle + picker button
        Rectangle {
            visible: Network.hasWifi
            Layout.fillWidth: true
            implicitHeight: Math.round(36 * root.uiScale)
            radius: Math.round(Theme.radius * root.uiScale)
            color: Network.wifiEnabled
                ? Qt.rgba(Theme.blue.r, Theme.blue.g, Theme.blue.b, 0.14)
                : Theme.surface
            border.width: Network.wifiConnected ? 1 : 0
            border.color: Network.limitedConnectivity ? Theme.yellow : Theme.blue

            RowLayout {
                anchors.fill: parent
                spacing: 0

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Rectangle {
                        anchors.fill: parent
                        radius: Math.round(Theme.radius * root.uiScale)
                        color: wifiMainHover.hovered ? Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.08) : "transparent"
                    }

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: Math.round(10 * root.uiScale)
                            rightMargin: Math.round(4 * root.uiScale)
                        }
                        spacing: Math.round(6 * root.uiScale)

                        Text {
                            text: Network.wifiEnabled
                                ? (Network.wifiConnected ? Network.wifiSignalIcon(Network.activeWifiSignal, true) : "󰤭")
                                : "󰤮"
                            color: Network.wifiConnected
                                ? (Network.limitedConnectivity ? Theme.yellow : Theme.blue)
                                : (Network.wifiEnabled ? Theme.fg : Theme.muted)
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: !Network.wifiEnabled
                                ? "Wi-Fi Off"
                                : (Network.wifiConnected ? Network.activeWifiSsid : "Wi-Fi")
                            color: Network.wifiConnected ? Theme.blue : Theme.fg
                            elide: Text.ElideRight
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round((Theme.fontSize - 1) * root.uiScale)
                                bold: true
                            }
                        }
                    }

                    HoverHandler {
                        id: wifiMainHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: Network.toggleWifi()
                    }

                    TapHandler {
                        acceptedButtons: Qt.RightButton
                        onTapped: root.networkRequested("wifi")
                    }
                }

                Rectangle {
                    Layout.fillHeight: true
                    Layout.topMargin: Math.round(7 * root.uiScale)
                    Layout.bottomMargin: Math.round(7 * root.uiScale)
                    implicitWidth: 1
                    color: Theme.muted
                    opacity: 0.45
                }

                Rectangle {
                    Layout.fillHeight: true
                    implicitWidth: Math.round(28 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: wifiOpenHover.hovered ? Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.12) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "󰅂"
                        color: wifiOpenHover.hovered ? Theme.blue : Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
                        }
                    }

                    HoverHandler {
                        id: wifiOpenHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: root.networkRequested("wifi")
                    }
                }
            }
        }

        // Bluetooth toggle + picker button
        Rectangle {
            visible: Network.hasBluetooth
            Layout.fillWidth: true
            implicitHeight: Math.round(36 * root.uiScale)
            radius: Math.round(Theme.radius * root.uiScale)
            color: Network.bluetoothEnabled
                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                : Theme.surface
            border.width: Network.bluetoothConnectedCount > 0 ? 1 : 0
            border.color: Theme.accent

            RowLayout {
                anchors.fill: parent
                spacing: 0

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Rectangle {
                        anchors.fill: parent
                        radius: Math.round(Theme.radius * root.uiScale)
                        color: btMainHover.hovered ? Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.08) : "transparent"
                    }

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: Math.round(10 * root.uiScale)
                            rightMargin: Math.round(4 * root.uiScale)
                        }
                        spacing: Math.round(6 * root.uiScale)

                        Text {
                            text: Network.barBluetoothIcon
                            color: !Network.bluetoothEnabled
                                ? Theme.muted
                                : (Network.bluetoothConnectedCount > 0 ? Theme.accent : Theme.fg)
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: Network.bluetoothShortStatus
                            color: Network.bluetoothConnectedCount > 0 ? Theme.accent : Theme.fg
                            elide: Text.ElideRight
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round((Theme.fontSize - 1) * root.uiScale)
                                bold: true
                            }
                        }
                    }

                    HoverHandler {
                        id: btMainHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: Network.toggleBluetooth()
                    }

                    TapHandler {
                        acceptedButtons: Qt.RightButton
                        onTapped: root.networkRequested("bluetooth")
                    }
                }

                Rectangle {
                    Layout.fillHeight: true
                    Layout.topMargin: Math.round(7 * root.uiScale)
                    Layout.bottomMargin: Math.round(7 * root.uiScale)
                    implicitWidth: 1
                    color: Theme.muted
                    opacity: 0.45
                }

                Rectangle {
                    Layout.fillHeight: true
                    implicitWidth: Math.round(28 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: btOpenHover.hovered ? Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.12) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "󰅂"
                        color: btOpenHover.hovered ? Theme.accent : Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
                        }
                    }

                    HoverHandler {
                        id: btOpenHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: root.networkRequested("bluetooth")
                    }
                }
            }
        }

        // VPN status / toggle button (shown when a VPN profile exists or Teleport is active)
        Rectangle {
            visible: Network.hasVpnSection
            Layout.fillWidth: true
            implicitHeight: Math.round(36 * root.uiScale)
            radius: Math.round(Theme.radius * root.uiScale)
            color: Network.vpnActive
                ? Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.16)
                : (vpnQuickHover.hovered ? Theme.muted : Theme.surface)
            border.width: Network.vpnActive ? 1 : 0
            border.color: Theme.green

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: Math.round(10 * root.uiScale)
                    rightMargin: Math.round(10 * root.uiScale)
                }
                spacing: Math.round(6 * root.uiScale)

                Text {
                    text: "󰖂"
                    color: Network.vpnActive ? Theme.green : Theme.muted
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: Network.vpnActive
                        ? (Network.activeVpn.isWifiman ? "Teleport" : Network.activeVpn.name)
                        : "VPN"
                    color: Network.vpnActive ? Theme.green : Theme.fg
                    elide: Text.ElideRight
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize - 1) * root.uiScale)
                        bold: true
                    }
                }
            }

            HoverHandler {
                id: vpnQuickHover
                cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
                acceptedButtons: Qt.LeftButton
                onTapped: {
                    if (Network.hasManagedVpns && !Network.vpnActive)
                        Network.togglePrimaryVpn();
                    else
                        root.networkRequested("vpn");
                }
            }

            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: root.networkRequested("vpn")
            }
        }
    }

    // Power Mode selector (Power Saver / Normal / Performance)
    Rectangle {
        visible: Power.powerProfilesAvailable
        Layout.fillWidth: true
        implicitHeight: Math.round(36 * root.uiScale)
        radius: Math.round(Theme.radius * root.uiScale)
        color: Theme.surface

        RowLayout {
            anchors {
                fill: parent
                margins: Math.round(3 * root.uiScale)
            }
            spacing: Math.round(4 * root.uiScale)

            Repeater {
                model: Power.hasPerformanceProfile
                    ? [
                        { profile: PowerProfile.PowerSaver, label: "Power Saver", icon: "󰌪", tone: "green" },
                        { profile: PowerProfile.Balanced, label: "Normal", icon: "󰾅", tone: "accent" },
                        { profile: PowerProfile.Performance, label: "Performance", icon: "󰓅", tone: "red" }
                    ]
                    : [
                        { profile: PowerProfile.PowerSaver, label: "Power Saver", icon: "󰌪", tone: "green" },
                        { profile: PowerProfile.Balanced, label: "Normal", icon: "󰾅", tone: "accent" }
                    ]

                Rectangle {
                    id: modeBtn
                    required property var modelData

                    readonly property bool selected: Power.powerProfile === modelData.profile
                    readonly property color accentColor: modelData.tone === "green"
                        ? Theme.green
                        : (modelData.tone === "red" ? Theme.red : Theme.accent)

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Math.max(4, Math.round((Theme.radius - 2) * root.uiScale))
                    color: selected
                        ? Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.18)
                        : (modeHover.hovered ? Theme.muted : "transparent")
                    border.width: selected ? 1 : 0
                    border.color: accentColor

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: Math.round(5 * root.uiScale)

                        Text {
                            text: modeBtn.modelData.icon
                            color: modeBtn.selected ? modeBtn.accentColor : Theme.muted
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            }
                        }

                        Text {
                            text: modeBtn.modelData.label
                            color: modeBtn.selected ? modeBtn.accentColor : Theme.fg
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round((Theme.fontSize - 1) * root.uiScale)
                                bold: modeBtn.selected
                            }
                        }
                    }

                    HoverHandler {
                        id: modeHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: Power.setPowerProfile(modeBtn.modelData.profile)
                    }
                }
            }
        }
    }
}
