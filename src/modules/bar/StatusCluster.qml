import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services
import qs.components

RowLayout {
    id: root

    property real uiScale: 1.0

    spacing: Math.round(Theme.spacing * uiScale)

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
        uiScale: root.uiScale

        readonly property bool showCpu: Config.stats.showCpu
            && Math.round(SystemStats.cpuUsage) >= Config.stats.cpuThreshold
        readonly property bool showMem: Config.stats.showMem
            && SystemStats.memUsage >= Config.stats.memThreshold
        readonly property bool showTemp: Config.stats.showCpuTemp
            && SystemStats.cpuTemp >= 0
            && SystemStats.cpuTemp >= Config.stats.tempThreshold

        visible: showCpu || showMem || showTemp

        Row {
            spacing: Math.round(12 * root.uiScale)

            Text {
                visible: statsPill.showCpu
                text: "  " + Math.round(SystemStats.cpuUsage) + "%"
                color: Math.round(SystemStats.cpuUsage) >= 85 ? Theme.red : Theme.yellow
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
                    bold: true
                }
            }

            Text {
                visible: statsPill.showMem
                text: "  " + SystemStats.memUsage + "%"
                color: SystemStats.memUsage >= 85 ? Theme.red : Theme.accent
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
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
                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
                    bold: true
                }
            }
        }
    }

    StatChip {
        id: mouseChip
        uiScale: root.uiScale
        visible: Config.stats.showMouseBattery
        label: "󰍽"
        value: Power.mouseLabel
        accentColor: Power.mouseLow
            ? Theme.red
            : (Power.mouseCharging ? Theme.green : Theme.yellow)

        SequentialAnimation on opacity {
            running: Power.mouseCritical
            loops: Animation.Infinite
            onRunningChanged: if (!running) mouseChip.opacity = 1.0
            NumberAnimation { to: 0.45; duration: 700; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1.0; duration: 700; easing.type: Easing.InOutSine }
        }
    }

    StatChip {
        id: headsetChip
        uiScale: root.uiScale
        visible: Config.stats.showHeadsetBattery
        interactive: true
        label: "󰋋"
        value: Power.headsetLabel
        accentColor: Power.headsetLow
            ? Theme.red
            : (Power.headsetCharging ? Theme.green : Theme.yellow)
        onClicked: ShellState.toggleAudio()

        SequentialAnimation on opacity {
            running: Power.headsetCritical
            loops: Animation.Infinite
            onRunningChanged: if (!running) headsetChip.opacity = 1.0
            NumberAnimation { to: 0.45; duration: 700; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1.0; duration: 700; easing.type: Easing.InOutSine }
        }
    }

    Pill {
        id: bedtimePill
        uiScale: root.uiScale
        visible: Bedtime.active
        interactive: true
        rightClickable: true

        onClicked: Bedtime.snooze()
        onRightClicked: Bedtime.triggerNudge()

        Text {
            id: bedtimeText
            text: Bedtime.lowHealth ? "󰒲  Go to bed" : "󰒲  Bedtime"
            color: Bedtime.lowHealth ? Theme.red : Theme.yellow
            font {
                family: Theme.fontFamily
                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                bold: true
            }

            SequentialAnimation on opacity {
                running: Bedtime.active
                loops: Animation.Infinite
                NumberAnimation {
                    to: 0.45
                    duration: Bedtime.lowHealth ? 700 : 1200
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    to: 1.0
                    duration: Bedtime.lowHealth ? 700 : 1200
                    easing.type: Easing.InOutSine
                }
            }
        }
    }

    Pill {
        id: clockPill
        uiScale: root.uiScale
        interactive: true
        rightClickable: true
        highlighted: ShellState.notificationsOpen

        onClicked: ShellState.toggleNotifications()
        onRightClicked: Notifications.toggleDnd()

        TapHandler {
            acceptedButtons: Qt.MiddleButton
            onTapped: Notifications.toggleManualBlur()
        }

        readonly property bool showNotifCluster: Config.modules.notifications
            && (Notifications.totalCount > 0 || Notifications.dnd || Notifications.privacyBlurActive)

        Row {
            spacing: Math.round(7 * root.uiScale)

            // Unread indicator dot (red pulsing on critical, accent otherwise)
            Rectangle {
                id: unreadDot
                visible: Config.modules.notifications && Notifications.unreadCount > 0 && !clockPill.highlighted
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(6 * root.uiScale)
                height: Math.round(6 * root.uiScale)
                radius: Math.round(3 * root.uiScale)
                color: Notifications.hasUnreadCritical ? Theme.red : Theme.accent

                SequentialAnimation on opacity {
                    running: unreadDot.visible && Notifications.hasUnreadCritical
                    loops: Animation.Infinite
                    onRunningChanged: if (!running) unreadDot.opacity = 1.0
                    NumberAnimation { to: 0.25; duration: 600; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0; duration: 600; easing.type: Easing.InOutSine }
                }
            }

            // Compact bell / DND / count badge when active
            Text {
                visible: clockPill.showNotifCluster
                anchors.verticalCenter: parent.verticalCenter
                text: (Notifications.dnd ? "󰂛" : "󰂚")
                    + (Notifications.totalCount > 0 ? (" " + Notifications.totalCount) : "")
                    + (Notifications.privacyBlurActive ? " 󰗹" : "")
                color: clockPill.highlighted
                    ? Theme.bg
                    : (Notifications.hasUnreadCritical
                        ? Theme.red
                        : (Notifications.dnd
                            ? Theme.yellow
                            : (Notifications.privacyBlurActive ? Theme.red : Theme.accent)))
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
                    bold: true
                }
            }

            // Subtle divider between notification badge and clock
            Rectangle {
                visible: clockPill.showNotifCluster
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(1, Math.round(1.5 * root.uiScale))
                height: Math.round(12 * root.uiScale)
                radius: width / 2
                color: clockPill.highlighted ? Theme.bg : Theme.muted
                opacity: clockPill.highlighted ? 0.45 : 0.65
            }

            // Clock & ISO week
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (Config.bar.showWeekNumber ? (Config.bar.weekPrefix + root.isoWeekNumber(clock.date) + "  ") : "")
                    + Qt.formatDateTime(clock.date, Config.bar.clockFormat)
                color: clockPill.highlighted
                    ? Theme.bg
                    : (Bedtime.lowHealth
                        ? Theme.red
                        : (Bedtime.active ? Theme.yellow : Theme.blue))
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
                    bold: true
                }
            }
        }
    }
}
