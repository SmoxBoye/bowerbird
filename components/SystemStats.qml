import QtQuick
import QtQuick.Layouts

RowLayout {
    property real cpuUsage: 0
    property int memUsage: 0
    property string mouseBattery: "Offline"

    spacing: 8

    Rectangle {
        color: theme.colBg
        radius: 8
        implicitWidth: cpuText.contentWidth + 24
        implicitHeight: 26
        Text {
            id: cpuText
            anchors.centerIn: parent
            text: "CPU: " + Math.round(cpuUsage) + "%"
            color: theme.colYellow
            font {
                family: theme.fontFamily
                pixelSize: theme.fontSize
                bold: true
            }
        }
    }

    Rectangle {
        color: theme.colBg
        radius: 8
        implicitWidth: memText.contentWidth + 24
        implicitHeight: 26
        Text {
            id: memText
            anchors.centerIn: parent
            text: "Mem: " + memUsage + "%"
            color: theme.colCyan
            font {
                family: theme.fontFamily
                pixelSize: theme.fontSize
                bold: true
            }
        }
    }

    Rectangle {
        color: theme.colBg
        radius: 8
        implicitWidth: batteryText.contentWidth + 24
        implicitHeight: 26
        Text {
            id: batteryText
            anchors.centerIn: parent
            text: "󰍽 " + mouseBattery
            color: theme.colYellow
            font {
                family: theme.fontFamily
                pixelSize: theme.fontSize
                bold: true
            }
        }
    }

    Rectangle {
        color: theme.colBg
        radius: 8
        implicitWidth: clockText.contentWidth + 24
        implicitHeight: 26
        Text {
            id: clockText
            anchors.centerIn: parent
            color: theme.colBlue
            font {
                family: theme.fontFamily
                pixelSize: theme.fontSize
                bold: true
            }
            text: Qt.formatDateTime(new Date(), "ddd, MMM dd - HH:mm")
            Timer {
                interval: 1000
                running: true
                repeat: true
                onTriggered: clockText.text = Qt.formatDateTime(new Date(), "ddd, MMM dd - HH:mm")
            }
        }
    }
}