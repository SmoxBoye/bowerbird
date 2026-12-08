import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services
import qs.components

RowLayout {
    id: root

    spacing: Theme.spacing

    function isoWeekNumber(date) {
        const d = new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()));
        const dayNum = d.getUTCDay() || 7;
        d.setUTCDate(d.getUTCDate() + 4 - dayNum);
        const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
        return Math.ceil((((d - yearStart) / 86400000) + 1) / 7);
    }

    SystemClock {
        id: clock
        precision: Config.bar.showClockSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    Pill {
        id: statsPill

        readonly property bool showCpu: Config.stats.showCpu
            && Math.round(SystemStats.cpuUsage) >= Config.stats.cpuThreshold
        readonly property bool showMem: Config.stats.showMem
            && SystemStats.memUsage >= Config.stats.memThreshold
        readonly property bool showTemp: Config.stats.showCpuTemp
            && SystemStats.cpuTemp >= 0
            && SystemStats.cpuTemp >= Config.stats.tempThreshold

        visible: showCpu || showMem || showTemp

        Row {
            spacing: 12

            Text {
                visible: statsPill.showCpu
                text: "  " + Math.round(SystemStats.cpuUsage) + "%"
                color: Math.round(SystemStats.cpuUsage) >= 85 ? Theme.red : Theme.yellow
                font {
                    family: Theme.fontFamily
                    pixelSize: Theme.fontSize
                    bold: true
                }
            }

            Text {
                visible: statsPill.showMem
                text: "  " + SystemStats.memUsage + "%"
                color: SystemStats.memUsage >= 85 ? Theme.red : Theme.accent
                font {
                    family: Theme.fontFamily
                    pixelSize: Theme.fontSize
                    bold: true
                }
            }

            Text {
                visible: statsPill.showTemp
                text: " " + SystemStats.cpuTemp + "°C"
                color: SystemStats.cpuTemp >= 85
                    ? Theme.red
                    : (SystemStats.cpuTemp >= 70 ? Theme.yellow : Theme.blue)
                font {
                    family: Theme.fontFamily
                    pixelSize: Theme.fontSize
                    bold: true
                }
            }
        }
    }

    StatChip {
        visible: Config.stats.showMouseBattery
        label: "󰍽"
        value: Power.mouseLabel
        accentColor: Power.mouseLow
            ? Theme.red
            : (Power.mouseCharging ? Theme.green : Theme.yellow)
    }

    StatChip {
        visible: Config.stats.showHeadsetBattery
        label: "󰋋"
        value: Power.headsetLabel
        accentColor: Power.headsetLow
            ? Theme.red
            : (Power.headsetCharging ? Theme.green : Theme.yellow)
    }

    StatChip {
        value: (Config.bar.showWeekNumber ? (Config.bar.weekPrefix + root.isoWeekNumber(clock.date) + "  ") : "")
            + Qt.formatDateTime(clock.date, Config.bar.clockFormat)
        accentColor: Theme.blue
    }
}
