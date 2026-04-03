import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

PanelWindow {
    id: root

    // Theme
    property color colBg: "#1a1b26"
    property color colFg: "#a9b1d6"
    property color colMuted: "#444b6a"
    property color colCyan: "#0db9d7"
    property color colBlue: "#bcd0fb"
    property color colYellow: "#e0af68"
    property string fontFamily: "JetBrainsMono Nerd Font"
    property int fontSize: 14

    // System data
    property real cpuUsage: 0
    property int memUsage: 0
    property string mouseBattery: "Offline"
    property real lastCpuIdle: 0
    property real lastCpuTotal: 0
    property real smoothingFactor: 0.3 // Adjust between 0.1 (very smooth) and 0.8 (responsive)

    // --- PROCESSES ---
    
    // CPU process
    Process {
        id: cpuProc
        command: ["sh", "-c", "head -1 /proc/stat"]
        stdout: SplitParser {
            onRead: data => {
                if (!data) return
                var p = data.trim().split(/\s+/)
                if (p[0] !== "cpu") return

                var idle = parseInt(p[4])
                var total = 0
                for (var i = 1; i <= 7; i++) {
                    total += parseInt(p[i])
                }

                if (lastCpuTotal > 0) {
                    var diffTotal = total - lastCpuTotal
                    var diffIdle = idle - lastCpuIdle
                    
                    if (diffTotal > 0) {
                        var rawUsage = 100 * (1 - (diffIdle / diffTotal))
                        cpuUsage = (rawUsage * smoothingFactor) + (cpuUsage * (1 - smoothingFactor))
                    }
                }

                lastCpuTotal = total
                lastCpuIdle = idle
            }
        }
    }

    // Memory process
    Process {
        id: memProc
        command: ["sh", "-c", "free | grep Mem"]
        stdout: SplitParser {
            onRead: data => {
                if (!data) return
                var parts = data.trim().split(/\s+/)
                var total = parseInt(parts[1]) || 1
                var used = parseInt(parts[2]) || 0
                memUsage = Math.round(100 * used / total)
            }
        }
    }

    // Mouse battery process
    Process {
        id: batteryProc
        command: ["sh", "-c", "solaar show 'PRO X Wireless' | grep -i 'Battery' | grep -oP '\\d+%' | head -n1"]
        stdout: SplitParser {
            onRead: data => {
                if (!data) {
                    mouseBattery = "Offline"
                    return
                }
                var percent = data.trim()
                if (percent) {
                    mouseBattery = percent
                } else {
                    mouseBattery = "Offline"
                }
            }
        }
    }

    // Master update timer (CPU & Memory every 2 seconds)
    Timer {
        id: masterUpdateTimer
        interval: 2000
        running: true
        repeat: true
        onTriggered: {
            cpuProc.running = true;
            memProc.running = true;
        }
    }

    // Battery timer (every 2 minutes)
    Timer {
        id: batteryTimer
        interval: 120000
        running: true
        repeat: true
        onTriggered: batteryProc.running = true
    }

    // --- UI LAYOUT ---

    anchors.top: true
    anchors.left: true
    anchors.right: true
    implicitHeight: 35
    color: "transparent"

    RowLayout {
        anchors.fill: parent
        anchors.margins: 4
        spacing: 12

        // Workspaces (Static 1-9)
        Rectangle {
            color: root.colBg
            radius: 8
            implicitHeight: 26
            implicitWidth: 230

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 4
                anchors.topMargin: 4
                anchors.bottomMargin: 4
                spacing: 0

                Repeater {
                    id: workspaces
                    model: 9
                    Text {
                        Layout.leftMargin: 4
                        Layout.rightMargin: 4
                        property int wsId: index + 1
                        property bool isActive: Hyprland.focusedWorkspace?.id === wsId
                        text: wsId
                        color: isActive ? root.colCyan : root.colMuted
                        font { family: root.fontFamily; pixelSize: root.fontSize; bold: true }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: Hyprland.dispatch("workspace " + wsId)
                        }
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }

        // CPU
        Rectangle {
            id: cpuRect
            color: root.colBg
            radius: 8
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            implicitWidth: cpuMetrics.width + 24
            implicitHeight: cpuMetrics.height + 12

            TextMetrics {
                id: cpuMetrics
                text: "CPU: 100%"
                font { family: root.fontFamily; pixelSize: root.fontSize; bold: true }
            }

            Text {
                anchors.centerIn: parent
                text: "CPU: " + Math.round(root.cpuUsage) + "%"
                color: root.colYellow
                font { family: root.fontFamily; pixelSize: root.fontSize; bold: true }
            }
        }

        // Memory
        Rectangle {
            id: memRect
            color: root.colBg
            radius: 8
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            implicitWidth: memMetrics.width + 24
            implicitHeight: memMetrics.height + 12

            TextMetrics {
                id: memMetrics
                text: "Mem: 100%"
                font { family: root.fontFamily; pixelSize: root.fontSize; bold: true }
            }

            Text {
                anchors.centerIn: parent
                text: "Mem: " + memUsage + "%"
                color: root.colCyan
                font { family: root.fontFamily; pixelSize: root.fontSize; bold: true }
            }
        }

        // Mouse Battery
        Rectangle {
            id: batteryRect
            color: root.colBg
            radius: 8
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            implicitHeight: batteryText.contentHeight + 12
            implicitWidth: batteryText.contentWidth + 24

            Text {
                id: batteryText
                anchors.centerIn: parent
                text: "󰍽 " + mouseBattery
                color: root.colYellow
                font { family: root.fontFamily; pixelSize: root.fontSize; bold: true }
            }
        }

        // Clock
        Rectangle {
            id: clockRect
            color: root.colBg
            radius: 8
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            implicitWidth: clockMetrics.width + 24
            implicitHeight: clockMetrics.height + 12

            TextMetrics {
                id: clockMetrics
                text: "Mon, Jan 01 - 00:00"
                font { family: root.fontFamily; pixelSize: root.fontSize; bold: true }
            }

            Text {
                id: clock
                anchors.centerIn: parent
                color: root.colBlue
                font { family: root.fontFamily; pixelSize: root.fontSize; bold: true }
                text: Qt.formatDateTime(new Date(), "ddd, MMM dd - HH:mm")

                Timer {
                    interval: 1000
                    running: true
                    repeat: true
                    onTriggered: clock.text = Qt.formatDateTime(new Date(), "ddd, MMM dd - HH:mm")
                }
            }
        }
    }
}
