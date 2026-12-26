import QtQuick
import QtQuick.Layouts
import Quickshell.Networking as QsNet
import qs.config
import qs.services

ColumnLayout {
    id: root

    property var networks: []
    property int selectedIndex: 0
    property real uiScale: 1.0

    signal rowActivated(int idx, var network)

    spacing: Math.round(6 * uiScale)

    Repeater {
        model: root.networks

        Rectangle {
            id: wifiRow
            required property var modelData
            required property int index

            readonly property bool selected: root.selectedIndex === index
            readonly property bool isConnecting: modelData.state === QsNet.ConnectionState.Connecting || modelData.stateChanging
            readonly property bool isSecured: modelData.security !== QsNet.WifiSecurityType.Open
                && modelData.security !== QsNet.WifiSecurityType.Owe
                && modelData.security !== QsNet.WifiSecurityType.Unknown

            Layout.fillWidth: true
            implicitHeight: Math.round(46 * root.uiScale)
            radius: Math.round(Theme.radius * root.uiScale)
            color: modelData.connected
                ? Qt.rgba(Theme.blue.r, Theme.blue.g, Theme.blue.b, 0.14)
                : ((wifiRowHover.containsMouse || selected) ? Theme.surface : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.5))
            border.width: (modelData.connected || selected) ? 1 : 0
            border.color: modelData.connected ? Theme.blue : Theme.muted

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: Math.round(12 * root.uiScale)
                    rightMargin: Math.round(10 * root.uiScale)
                }
                spacing: Math.round(10 * root.uiScale)

                Text {
                    text: Network.wifiSignalIcon(wifiRow.modelData.signalStrength, wifiRow.modelData.connected)
                    color: wifiRow.modelData.connected ? Theme.blue : Theme.fg
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 3) * root.uiScale)
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(1 * root.uiScale)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(6 * root.uiScale)

                        Text {
                            Layout.fillWidth: true
                            text: wifiRow.modelData.name
                            textFormat: Text.PlainText
                            color: wifiRow.modelData.connected ? Theme.blue : Theme.fg
                            elide: Text.ElideRight
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                bold: wifiRow.modelData.connected
                            }
                        }

                        Text {
                            visible: wifiRow.isSecured
                            text: "󰌾"
                            color: Theme.muted
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: {
                            const parts = [];
                            if (wifiRow.modelData.connected)
                                parts.push(Network.limitedConnectivity ? "Connected (limited)" : "Connected");
                            else if (wifiRow.isConnecting)
                                parts.push("Connecting…");
                            else if (wifiRow.modelData.known)
                                parts.push("Saved");
                            const sec = Network.wifiSecurityLabel(wifiRow.modelData.security);
                            if (sec)
                                parts.push(sec);
                            parts.push(Math.round(wifiRow.modelData.signalStrength * 100) + "%");
                            return parts.join(" · ");
                        }
                        color: wifiRow.modelData.connected ? Theme.green : Theme.muted
                        elide: Text.ElideRight
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                        }
                    }
                }

                Rectangle {
                    visible: wifiRow.modelData.known
                    implicitWidth: Math.round(28 * root.uiScale)
                    implicitHeight: Math.round(28 * root.uiScale)
                    radius: Math.round(6 * root.uiScale)
                    color: wifiForgetMouse.containsMouse ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.2) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "󰆴"
                        color: wifiForgetMouse.containsMouse ? Theme.red : Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        }
                    }

                    MouseArea {
                        id: wifiForgetMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Network.forgetWifi(wifiRow.modelData)
                    }
                }

                Rectangle {
                    implicitHeight: Math.round(28 * root.uiScale)
                    implicitWidth: wifiActLbl.implicitWidth + Math.round(16 * root.uiScale)
                    radius: Math.round(6 * root.uiScale)
                    color: wifiRow.modelData.connected
                        ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.16)
                        : Qt.rgba(Theme.blue.r, Theme.blue.g, Theme.blue.b, 0.16)

                    Text {
                        id: wifiActLbl
                        anchors.centerIn: parent
                        text: wifiRow.modelData.connected
                            ? "Disconnect"
                            : (wifiRow.isConnecting ? "…" : "Connect")
                        color: wifiRow.modelData.connected ? Theme.red : Theme.blue
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                            bold: true
                        }
                    }
                }
            }

            MouseArea {
                id: wifiRowHover
                anchors.fill: parent
                z: -1
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.rowActivated(wifiRow.index, wifiRow.modelData)
            }
        }
    }

    Text {
        visible: root.networks.length === 0
        Layout.fillWidth: true
        Layout.topMargin: Math.round(18 * root.uiScale)
        Layout.bottomMargin: Math.round(18 * root.uiScale)
        horizontalAlignment: Text.AlignHCenter
        text: !Network.hasWifi
            ? (Network.wiredConnected ? "Wired Ethernet connected (no Wi-Fi adapter)" : "No Wi-Fi adapter detected")
            : (!Network.wifiEnabled ? "Wi-Fi is turned off" : (Network.wifiScanning ? "Scanning for networks…" : "No Wi-Fi networks found"))
        color: Theme.muted
        font {
            family: Theme.fontFamily
            pixelSize: Math.round(Theme.fontSize * root.uiScale)
        }
    }
}
