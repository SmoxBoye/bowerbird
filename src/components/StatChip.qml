import QtQuick
import qs.config

Pill {
    id: root

    property string label: ""
    property string value: ""
    property color accentColor: Theme.fg

    Text {
        id: chipText
        text: (root.label.length > 0 && root.value.length > 0)
            ? (root.label + " " + root.value)
            : (root.label.length > 0 ? root.label : root.value)
        color: root.accentColor
        font {
            family: Theme.fontFamily
            pixelSize: Math.round(Theme.fontSize * root.uiScale)
            bold: true
        }
    }
}
