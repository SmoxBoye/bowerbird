import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import qs.config
import qs.services

ColumnLayout {
    id: root

    property var devices: []
    property int selectedIndex: 0
    property real uiScale: 1.0

    signal rowActivated(int idx, var device)

    spacing: Math.round(6 * uiScale)

    Repeater {
        model: root.devices

        Rectangle {
            id: btRow
            required property var modelData
            required property int index

            readonly property bool selected: root.selectedIndex === index
            readonly property bool isBusy: modelData.pairing
                || modelData.state === BluetoothDeviceState.Connecting
                || modelData.state === BluetoothDeviceState.Disconnecting
            readonly property bool isPaired: modelData.paired || modelData.bonded

            Layout.fillWidth: true
            implicitHeight: Math.round(46 * root.uiScale)
            radius: Math.round(Theme.radius * root.uiScale)
            color: modelData.connected
                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                : ((btRowHover.containsMouse || selected) ? Theme.surface : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.5))
            border.width: (modelData.connected || selected) ? 1 : 0
            border.color: modelData.connected ? Theme.accent : Theme.muted

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: Math.round(12 * root.uiScale)
                    rightMargin: Math.round(10 * root.uiScale)
                }
                spacing: Math.round(10 * root.uiScale)

                Text {
                    text: Network.btDeviceIcon(btRow.modelData.icon)
                    color: btRow.modelData.connected ? Theme.accent : Theme.fg
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 3) * root.uiScale)
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(1 * root.uiScale)

                    Text {
                        Layout.fillWidth: true
                        text: Network.btDeviceLabel(btRow.modelData)
                        textFormat: Text.PlainText
                        color: btRow.modelData.connected ? Theme.accent : Theme.fg
                        elide: Text.ElideRight
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            bold: btRow.modelData.connected
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: {
                            const parts = [];
                            if (btRow.modelData.pairing)
                                parts.push("Pairing…");
                            else if (btRow.modelData.state === BluetoothDeviceState.Connecting)
                                parts.push("Connecting…");
                            else if (btRow.modelData.state === BluetoothDeviceState.Disconnecting)
                                parts.push("Disconnecting…");
                            else if (btRow.modelData.connected)
                                parts.push("Connected");
                            else if (btRow.isPaired)
                                parts.push("Paired");
                            else
                                parts.push("Available");

                            if (btRow.modelData.batteryAvailable) {
                                const rawBat = btRow.modelData.battery;
                                const pct = Math.round(rawBat <= 1.0 ? rawBat * 100 : rawBat);
                                parts.push("󰁹 " + pct + "%");
                            }
                            return parts.join(" · ");
                        }
                        color: btRow.modelData.connected ? Theme.green : Theme.muted
                        elide: Text.ElideRight
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                        }
                    }
                }

                Rectangle {
                    visible: btRow.isPaired
                    implicitWidth: Math.round(28 * root.uiScale)
                    implicitHeight: Math.round(28 * root.uiScale)
                    radius: Math.round(6 * root.uiScale)
                    color: btForgetMouse.containsMouse ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.2) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "󰆴"
                        color: btForgetMouse.containsMouse ? Theme.red : Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        }
                    }

                    MouseArea {
                        id: btForgetMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Network.forgetBluetooth(btRow.modelData)
                    }
                }

                Rectangle {
                    implicitHeight: Math.round(28 * root.uiScale)
                    implicitWidth: btActLbl.implicitWidth + Math.round(16 * root.uiScale)
                    radius: Math.round(6 * root.uiScale)
                    color: btRow.modelData.connected
                        ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.16)
                        : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)

                    Text {
                        id: btActLbl
                        anchors.centerIn: parent
                        text: btRow.modelData.connected
                            ? "Disconnect"
                            : (btRow.isBusy ? "…" : (btRow.isPaired ? "Connect" : "Pair"))
                        color: btRow.modelData.connected ? Theme.red : Theme.accent
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                            bold: true
                        }
                    }
                }
            }

            MouseArea {
                id: btRowHover
                anchors.fill: parent
                z: -1
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.rowActivated(btRow.index, btRow.modelData)
            }
        }
    }

    Text {
        visible: root.devices.length === 0
        Layout.fillWidth: true
        Layout.topMargin: Math.round(18 * root.uiScale)
        Layout.bottomMargin: Math.round(18 * root.uiScale)
        horizontalAlignment: Text.AlignHCenter
        text: !Network.bluetoothEnabled
            ? "Bluetooth is turned off"
            : (Network.bluetoothDiscovering ? "Scanning for nearby devices…" : "No paired devices — press Scan Devices to pair")
        color: Theme.muted
        font {
            family: Theme.fontFamily
            pixelSize: Math.round(Theme.fontSize * root.uiScale)
        }
    }
}
