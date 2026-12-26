import QtQuick
import qs.config
import qs.services
import qs.components

Pill {
    id: root

    readonly property var activeTimer: Timers.primaryTimer
    readonly property int extraCount: Math.max(0, Timers.timers.length - 1)
    readonly property bool isFinished: activeTimer !== null && activeTimer.finished
    readonly property bool isPaused: activeTimer !== null && activeTimer.paused
    readonly property bool isSoon: activeTimer !== null && !activeTimer.finished && activeTimer.remainingSeconds <= 30

    visible: Config.modules.timers && activeTimer !== null
    interactive: true
    rightClickable: true

    onClicked: {
        if (activeTimer)
            Timers.togglePause(activeTimer.id);
    }
    onRightClicked: {
        if (activeTimer)
            Timers.cancel(activeTimer.id);
    }

    Row {
        spacing: Math.round(6 * root.uiScale)

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.isFinished ? "󱎫" : (root.isPaused ? "󰏤" : "󱎫")
            color: root.isFinished
                ? Theme.green
                : (root.isPaused ? Theme.muted : (root.isSoon ? Theme.yellow : Theme.accent))
            font {
                family: Theme.fontFamily
                pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
            }
        }

        Text {
            id: timerText
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: {
                if (!root.activeTimer)
                    return "";
                const base = root.isFinished
                    ? (root.activeTimer.label ? (root.activeTimer.label + "!") : "Done!")
                    : Timers.formatRemaining(root.activeTimer.remainingSeconds);
                const lbl = (!root.isFinished && root.activeTimer.label && root.activeTimer.label.length <= 12)
                    ? (" " + root.activeTimer.label)
                    : "";
                const more = root.extraCount > 0 ? (" +" + root.extraCount) : "";
                return base + lbl + more;
            }
            color: root.isFinished
                ? Theme.green
                : (root.isPaused ? Theme.muted : (root.isSoon ? Theme.yellow : Theme.fg))
            font {
                family: Theme.fontFamily
                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                bold: true
            }

            SequentialAnimation on opacity {
                running: root.visible && (root.isFinished || root.isSoon)
                loops: Animation.Infinite
                onRunningChanged: if (!running) timerText.opacity = 1.0
                NumberAnimation { to: 0.45; duration: 600; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 600; easing.type: Easing.InOutSine }
            }
        }
    }
}
