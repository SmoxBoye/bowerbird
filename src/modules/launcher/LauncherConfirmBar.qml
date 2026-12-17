import QtQuick
import QtQuick.Layouts
import qs.config

Rectangle {
    id: root

    property var pendingAction: null
    property bool confirmArmed: false
    property real confirmProgress: 0
    property real uiScale: 1.0

    signal confirmed()

    Layout.fillWidth: true
    implicitHeight: Math.round(44 * uiScale)
    radius: Math.round(Theme.radius * uiScale)
    color: Theme.surface
    clip: true

    RowLayout {
        anchors {
            fill: parent
            leftMargin: Math.round(12 * root.uiScale)
            rightMargin: Math.round(12 * root.uiScale)
        }
        spacing: Math.round(10 * root.uiScale)

        Text {
            text: root.pendingAction ? root.pendingAction.glyph : ""
            color: root.pendingAction ? root.pendingAction.accentColor : Theme.red
            font {
                family: Theme.fontFamily
                pixelSize: Math.round((Theme.fontSize + 3) * root.uiScale)
            }
        }

        Text {
            Layout.fillWidth: true
            text: root.pendingAction ? ("Confirm " + root.pendingAction.title + "?") : ""
            color: Theme.fg
            font {
                family: Theme.fontFamily
                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                bold: true
            }
        }

        Rectangle {
            implicitHeight: Math.round(26 * root.uiScale)
            implicitWidth: confirmBtnText.implicitWidth + Math.round(18 * root.uiScale)
            radius: Math.round(6 * root.uiScale)
            color: root.confirmArmed
                ? (root.pendingAction ? root.pendingAction.accentColor : Theme.red)
                : Theme.bg

            Text {
                id: confirmBtnText
                anchors.centerIn: parent
                text: root.confirmArmed ? "Enter to confirm" : "Hold on..."
                color: root.confirmArmed ? Theme.bg : Theme.muted
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                    bold: true
                }
            }

            HoverHandler {
                cursorShape: root.confirmArmed ? Qt.PointingHandCursor : Qt.ArrowCursor
            }

            TapHandler {
                enabled: root.confirmArmed
                acceptedButtons: Qt.LeftButton
                onTapped: root.confirmed()
            }
        }
    }

    // Cooldown progress bar along bottom edge
    Rectangle {
        anchors {
            left: parent.left
            bottom: parent.bottom
        }
        height: Math.max(2, Math.round(3 * root.uiScale))
        width: parent.width * root.confirmProgress
        color: root.pendingAction ? root.pendingAction.accentColor : Theme.red
    }
}
