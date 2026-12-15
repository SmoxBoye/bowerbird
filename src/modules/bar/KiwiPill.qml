import QtQuick
import qs.config
import qs.services
import qs.components

Pill {
    id: root

    visible: Config.bar.showKiwi && Kiwi.available
    interactive: true
    rightClickable: true
    scrollable: true
    highlighted: ShellState.kiwiOpen
    highlightColor: Theme.surface

    readonly property bool isFlashing: Kiwi.enabled && Kiwi.flashEnabled && Kiwi.peakFlash > 0.10
    readonly property bool isEngaged: Kiwi.enabled && Kiwi.avgReduction >= 0.03

    readonly property color iconColor: {
        if (!Kiwi.enabled)
            return Theme.muted;
        if (isFlashing)
            return Theme.yellow;
        if (isEngaged)
            return Theme.green;
        return Theme.blue;
    }

    onClicked: Kiwi.toggle(true)
    onRightClicked: ShellState.toggleKiwi()
    onWheeled: deltaY => {
        const dir = deltaY > 0 ? 1 : -1;
        Kiwi.adjustCeiling(dir * Config.kiwi.step, true);
    }

    Row {
        spacing: Math.round(6 * root.uiScale)

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Kiwi.enabled ? (root.isEngaged || root.isFlashing ? "󰃠" : "󰃟") : "󰃞"
            color: root.iconColor
            font {
                family: Theme.fontFamily
                pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
            }

            Behavior on color {
                ColorAnimation { duration: Theme.animNormal }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: Kiwi.enabled
            text: Kiwi.ceilingPercent + "%"
            color: root.isFlashing
                ? Theme.yellow
                : (root.isEngaged ? Theme.fg : Theme.muted)
            font {
                family: Theme.fontFamily
                pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                bold: true
            }

            Behavior on color {
                ColorAnimation { duration: Theme.animNormal }
            }
        }

        // Subtle lightning bolt indicator when Flashbang Guard is armed while Kiwi is active
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: Kiwi.enabled && Kiwi.flashEnabled
            text: "󱐋"
            color: root.isFlashing ? Theme.yellow : (root.isEngaged ? Theme.accent : Theme.muted)
            font {
                family: Theme.fontFamily
                pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
            }

            Behavior on color {
                ColorAnimation { duration: Theme.animNormal }
            }
        }
    }
}
