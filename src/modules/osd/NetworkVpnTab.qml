import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services

ColumnLayout {
    id: root

    property var connections: []
    property int selectedIndex: 0
    property real uiScale: 1.0

    signal rowActivated(int idx, var connection)

    spacing: Math.round(6 * uiScale)

    Repeater {
        model: root.connections

        Rectangle {
            id: vpnRow
            required property var modelData
            required property int index

            readonly property bool selected: root.selectedIndex === index

            Layout.fillWidth: true
            implicitHeight: Math.round(46 * root.uiScale)
            radius: Math.round(Theme.radius * root.uiScale)
            color: modelData.active
                ? Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.14)
                : ((vpnRowHover.hovered || selected) ? Theme.surface : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.5))
            border.width: (modelData.active || selected) ? 1 : 0
            border.color: modelData.active ? Theme.green : Theme.muted

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: Math.round(12 * root.uiScale)
                    rightMargin: Math.round(10 * root.uiScale)
                }
                spacing: Math.round(10 * root.uiScale)

                Text {
                    text: "󰖂"
                    color: vpnRow.modelData.active ? Theme.green : Theme.muted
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
                        text: vpnRow.modelData.displayName
                        textFormat: Text.PlainText
                        color: vpnRow.modelData.active ? Theme.green : Theme.fg
                        elide: Text.ElideRight
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            bold: vpnRow.modelData.active
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: (vpnRow.modelData.active ? "Connected" : "Disconnected")
                            + " · " + (vpnRow.modelData.type === "wireguard" ? "WireGuard" : "VPN")
                            + (vpnRow.modelData.isWifiman ? " · Managed by WiFiman" : "")
                        color: vpnRow.modelData.active ? Theme.green : Theme.muted
                        elide: Text.ElideRight
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                        }
                    }
                }

                Rectangle {
                    implicitHeight: Math.round(28 * root.uiScale)
                    implicitWidth: vpnActLbl.implicitWidth + Math.round(16 * root.uiScale)
                    radius: Math.round(6 * root.uiScale)
                    color: vpnRow.modelData.active
                        ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.16)
                        : Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.16)

                    Text {
                        id: vpnActLbl
                        anchors.centerIn: parent
                        text: vpnRow.modelData.active ? "Disconnect" : "Connect"
                        color: vpnRow.modelData.active ? Theme.red : Theme.green
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                            bold: true
                        }
                    }
                }
            }

            HoverHandler {
                id: vpnRowHover
                cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
                acceptedButtons: Qt.LeftButton
                onTapped: root.rowActivated(vpnRow.index, vpnRow.modelData)
            }
        }
    }

    Text {
        visible: !Network.hasManagedVpns
        Layout.fillWidth: true
        Layout.topMargin: Math.round(6 * root.uiScale)
        Layout.bottomMargin: Math.round(4 * root.uiScale)
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
        text: "Tip: import a WireGuard .conf into NetworkManager for 1-click toggling without WiFiman"
        color: Theme.muted
        font {
            family: Theme.fontFamily
            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
        }
    }
}
