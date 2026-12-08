import QtQuick
import qs.config
import qs.services
import qs.components

Pill {
    id: root

    interactive: true
    highlighted: ShellState.launcherOpen
    minWidth: 40

    onClicked: ShellState.toggleLauncher()

    Text {
        text: Config.bar.menuIcon
        color: root.highlighted ? Theme.bg : Theme.accent
        font {
            family: Theme.fontFamily
            pixelSize: Math.round(Theme.fontSize * root.uiScale)
            bold: true
        }
    }
}
