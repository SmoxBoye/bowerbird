import QtQuick
import QtQuick.Layouts
import qs.config

Rectangle {
    id: root

    property real uiScale: 1.0
    property bool shown: false
    property string labelText: ""
    property color labelColor: Theme.fg
    property string iconGlyph: ""
    property color accentColor: Theme.accent
    property color cardBorderColor: Theme.muted
    property real fillRatio: 0.0

    anchors.fill: parent
    radius: Math.round((Theme.radius + 6) * uiScale)
    color: Theme.bg
    border.width: 1
    border.color: cardBorderColor
    opacity: shown ? 0.96 : 0.0

    Behavior on opacity {
        NumberAnimation {
            duration: root.shown ? 100 : 220
            easing.type: Easing.OutCubic
        }
    }

    ColumnLayout {
        anchors {
            fill: parent
            topMargin: Math.round(12 * root.uiScale)
            bottomMargin: Math.round(12 * root.uiScale)
            leftMargin: Math.round(8 * root.uiScale)
            rightMargin: Math.round(8 * root.uiScale)
        }
        spacing: Math.round(10 * root.uiScale)

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: root.labelText
            color: root.labelColor
            font {
                family: Theme.fontFamily
                pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                bold: true
            }
        }

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.fillHeight: true
            implicitWidth: Math.round(8 * root.uiScale)
            radius: Math.round(4 * root.uiScale)
            color: Theme.surface
            clip: true

            Rectangle {
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                }
                height: Math.round(parent.height * Math.max(0, Math.min(1, root.fillRatio)))
                radius: parent.radius
                color: root.accentColor

                Behavior on height {
                    NumberAnimation {
                        duration: 85
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: root.iconGlyph
            color: root.accentColor
            font {
                family: Theme.fontFamily
                pixelSize: Math.round((Theme.fontSize + 4) * root.uiScale)
            }
        }
    }
}
