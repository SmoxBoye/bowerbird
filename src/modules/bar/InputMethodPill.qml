import QtQuick
import qs.config
import qs.services
import qs.components

Pill {
    id: root

    interactive: true
    visible: Config.bar.showInputMethod && KeyboardLayout.isJapanese

    onClicked: KeyboardLayout.setSwedish()

    Text {
        text: "あ JP"
        color: Theme.accent
        font {
            family: Theme.fontFamily
            pixelSize: Math.round(Theme.fontSize * root.uiScale)
            bold: true
        }
    }
}
