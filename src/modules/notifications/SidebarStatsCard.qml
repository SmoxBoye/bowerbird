import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services

Rectangle {
    id: root

    property real uiScale: 1.0

    signal audioRequested()

    visible: Config.stats.showCpu || Config.stats.showMem || (Config.stats.showCpuTemp && SystemStats.cpuTemp >= 0)
        || Config.stats.showMouseBattery || Config.stats.showHeadsetBattery
        || (Config.stats.showLaptopBattery && Power.hasLaptopBattery)
    implicitHeight: statsOverviewCol.implicitHeight + Math.round(16 * uiScale)
    radius: Math.round(Theme.radius * uiScale)
    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.65)
    border.width: 1
    border.color: Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.4)

    ColumnLayout {
        id: statsOverviewCol
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: Math.round(8 * root.uiScale)
        }
        spacing: Math.round(6 * root.uiScale)

        // CPU / RAM / Temp row (always live inside sidebar)
        RowLayout {
            visible: Config.stats.showCpu || Config.stats.showMem || (Config.stats.showCpuTemp && SystemStats.cpuTemp >= 0)
            Layout.fillWidth: true
            spacing: Math.round(8 * root.uiScale)

            Rectangle {
                visible: Config.stats.showCpu
                Layout.fillWidth: true
                implicitHeight: Math.round(28 * root.uiScale)
                radius: Math.round(6 * root.uiScale)
                color: Theme.bg

                RowLayout {
                    anchors.centerIn: parent
                    spacing: Math.round(6 * root.uiScale)

                    Text {
                        text: ""
                        color: Math.round(SystemStats.cpuUsage) >= 85 ? Theme.red : Theme.yellow
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        }
                    }

                    Text {
                        text: Math.round(SystemStats.cpuUsage) + "%"
                        color: Theme.fg
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            bold: true
                        }
                    }
                }
            }

            Rectangle {
                visible: Config.stats.showMem
                Layout.fillWidth: true
                implicitHeight: Math.round(28 * root.uiScale)
                radius: Math.round(6 * root.uiScale)
                color: Theme.bg

                RowLayout {
                    anchors.centerIn: parent
                    spacing: Math.round(6 * root.uiScale)

                    Text {
                        text: ""
                        color: SystemStats.memUsage >= 85 ? Theme.red : Theme.accent
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        }
                    }

                    Text {
                        text: SystemStats.memUsage + "%"
                        color: Theme.fg
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            bold: true
                        }
                    }
                }
            }

            Rectangle {
                visible: Config.stats.showCpuTemp && SystemStats.cpuTemp >= 0
                Layout.fillWidth: true
                implicitHeight: Math.round(28 * root.uiScale)
                radius: Math.round(6 * root.uiScale)
                color: Theme.bg

                RowLayout {
                    anchors.centerIn: parent
                    spacing: Math.round(5 * root.uiScale)

                    Text {
                        text: ""
                        color: SystemStats.cpuTemp >= 85
                            ? Theme.red
                            : (SystemStats.cpuTemp >= 70 ? Theme.yellow : Theme.blue)
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        }
                    }

                    Text {
                        text: SystemStats.cpuTemp + "°C"
                        color: Theme.fg
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            bold: true
                        }
                    }
                }
            }
        }

        // Wireless Mouse, Headset & Laptop Battery row (side-by-side when <=2 shown; battery drops to own row if all 3 shown)
        readonly property bool showLaptop: Config.stats.showLaptopBattery && Power.hasLaptopBattery
        readonly property bool laptopInline: showLaptop && !(Config.stats.showMouseBattery && Config.stats.showHeadsetBattery)

        RowLayout {
            visible: Config.stats.showMouseBattery || Config.stats.showHeadsetBattery || statsOverviewCol.laptopInline
            Layout.fillWidth: true
            spacing: Math.round(8 * root.uiScale)

            Rectangle {
                visible: Config.stats.showMouseBattery
                Layout.fillWidth: true
                implicitHeight: Math.round(30 * root.uiScale)
                radius: Math.round(6 * root.uiScale)
                color: Theme.bg

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: Math.round(10 * root.uiScale)
                        rightMargin: Math.round(10 * root.uiScale)
                    }
                    spacing: Math.round(6 * root.uiScale)

                    Text {
                        text: "󰍽"
                        color: Power.mouseLow
                            ? Theme.red
                            : (Power.mouseCharging ? Theme.green : Theme.yellow)
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Mouse"
                        color: Theme.muted
                        elide: Text.ElideRight
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                        }
                    }

                    Text {
                        text: Power.mouseLabel
                        color: Power.mouseLow
                            ? Theme.red
                            : (Power.mouseCharging ? Theme.green : Theme.fg)
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            bold: true
                        }
                    }
                }
            }

            Rectangle {
                visible: Config.stats.showHeadsetBattery
                Layout.fillWidth: true
                implicitHeight: Math.round(30 * root.uiScale)
                radius: Math.round(6 * root.uiScale)
                color: headsetBtnHover.hovered ? Theme.muted : Theme.bg

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: Math.round(10 * root.uiScale)
                        rightMargin: Math.round(10 * root.uiScale)
                    }
                    spacing: Math.round(6 * root.uiScale)

                    Text {
                        text: "󰋋"
                        color: Power.headsetLow
                            ? Theme.red
                            : (Power.headsetCharging ? Theme.green : Theme.yellow)
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Headset"
                        color: Theme.muted
                        elide: Text.ElideRight
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                        }
                    }

                    Text {
                        text: Power.headsetLabel
                        color: Power.headsetLow
                            ? Theme.red
                            : (Power.headsetCharging ? Theme.green : Theme.fg)
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            bold: true
                        }
                    }
                }

                HoverHandler {
                    id: headsetBtnHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: root.audioRequested()
                }
            }

            Rectangle {
                visible: statsOverviewCol.laptopInline
                Layout.fillWidth: true
                implicitHeight: Math.round(30 * root.uiScale)
                radius: Math.round(6 * root.uiScale)
                color: Theme.bg

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: Math.round(10 * root.uiScale)
                        rightMargin: Math.round(10 * root.uiScale)
                    }
                    spacing: Math.round(6 * root.uiScale)

                    Text {
                        text: Power.laptopIcon
                        color: Power.laptopLow
                            ? Theme.red
                            : ((Power.laptopCharging || Power.laptopFull)
                                ? Theme.green
                                : (Power.laptopPercent <= 35 ? Theme.yellow : Theme.blue))
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: Power.laptopStatusDetail || "Battery"
                        color: Theme.muted
                        elide: Text.ElideRight
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                        }
                    }

                    Text {
                        text: Power.laptopLabel
                        color: Power.laptopLow
                            ? Theme.red
                            : ((Power.laptopCharging || Power.laptopFull) ? Theme.green : Theme.fg)
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            bold: true
                        }
                    }
                }
            }
        }

        // Dedicated laptop battery row when both Mouse and Headset are also shown
        Rectangle {
            visible: statsOverviewCol.showLaptop && !statsOverviewCol.laptopInline
            Layout.fillWidth: true
            implicitHeight: Math.round(30 * root.uiScale)
            radius: Math.round(6 * root.uiScale)
            color: Theme.bg

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: Math.round(10 * root.uiScale)
                    rightMargin: Math.round(10 * root.uiScale)
                }
                spacing: Math.round(8 * root.uiScale)

                Text {
                    text: Power.laptopIcon
                    color: Power.laptopLow
                        ? Theme.red
                        : ((Power.laptopCharging || Power.laptopFull)
                            ? Theme.green
                            : (Power.laptopPercent <= 35 ? Theme.yellow : Theme.blue))
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                    }
                }

                Text {
                    text: "Battery"
                    color: Theme.muted
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: Power.laptopStatusDetail
                    color: Theme.muted
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignRight
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                    }
                }

                Text {
                    text: Power.laptopLabel
                    color: Power.laptopLow
                        ? Theme.red
                        : ((Power.laptopCharging || Power.laptopFull) ? Theme.green : Theme.fg)
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        bold: true
                    }
                }
            }
        }
    }
}
