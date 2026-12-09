import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.components

Pill {
    id: root

    required property PanelWindow panelWindow
    interactive: true
    rightClickable: true
    visible: Privacy.anyActive

    onClicked: popup.toggle(root)
    onRightClicked: {
        if (Privacy.micActive)
            Privacy.toggleMicMute();
        else
            popup.toggle(root);
    }

    Row {
        spacing: Math.round(8 * root.uiScale)

        // Subtle live indicator dot
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(7 * root.uiScale)
            height: Math.round(7 * root.uiScale)
            radius: Math.round(4 * root.uiScale)
            color: Privacy.criticalActive ? Theme.red : Theme.yellow

            SequentialAnimation on opacity {
                running: root.visible
                loops: Animation.Infinite
                NumberAnimation {
                    to: 0.3
                    duration: Privacy.criticalActive ? 850 : 1300
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    to: 1.0
                    duration: Privacy.criticalActive ? 850 : 1300
                    easing.type: Easing.InOutSine
                }
            }
        }

        // Webcam
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: Privacy.cameraActive
            text: "󰄀"
            color: Theme.red
            font {
                family: Theme.fontFamily
                pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
            }
        }

        // Screen share / recording
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: Privacy.screenActive
            text: "󰍹"
            color: Theme.red
            font {
                family: Theme.fontFamily
                pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
            }
        }

        // Remote desktop
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: Privacy.remoteDesktopActive
            text: "󰢹"
            color: Theme.red
            font {
                family: Theme.fontFamily
                pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
            }
        }

        // Microphone (red when live, muted yellow glyph when muted)
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: Privacy.micActive
            text: Privacy.micMuted ? "󰍭" : "󰍬"
            color: Privacy.micMuted ? Theme.yellow : Theme.red
            font {
                family: Theme.fontFamily
                pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
            }
        }

        // System / app audio capture
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: Privacy.audioCaptureActive
            text: "󰕾"
            color: Theme.yellow
            font {
                family: Theme.fontFamily
                pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
            }
        }
    }

    PrivacyPopup {
        id: popup
        panelWindow: root.panelWindow
        uiScale: root.uiScale
    }
}
