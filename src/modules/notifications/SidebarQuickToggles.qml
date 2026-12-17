import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services

RowLayout {
    id: root

    property real uiScale: 1.0

    spacing: Math.round(8 * uiScale)

    // Do Not Disturb
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: Math.round(36 * root.uiScale)
        radius: Math.round(Theme.radius * root.uiScale)
        color: Notifications.dnd
            ? Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.16)
            : (dndHover.hovered ? Theme.muted : Theme.surface)
        border.width: Notifications.dnd ? 1 : 0
        border.color: Theme.yellow

        RowLayout {
            anchors.centerIn: parent
            spacing: Math.round(6 * root.uiScale)

            Text {
                text: Notifications.dnd ? "󰂛" : "󰂚"
                color: Notifications.dnd ? Theme.yellow : Theme.muted
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
                }
            }

            Text {
                text: Notifications.dnd ? "DND On" : "DND"
                color: Notifications.dnd ? Theme.yellow : Theme.fg
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
                    bold: true
                }
            }
        }

        HoverHandler {
            id: dndHover
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: Notifications.toggleDnd()
        }
    }

    // Notification Privacy Blur
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: Math.round(36 * root.uiScale)
        radius: Math.round(Theme.radius * root.uiScale)
        color: Notifications.privacyBlurActive
            ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.16)
            : (blurHover.hovered ? Theme.muted : Theme.surface)
        border.width: Notifications.privacyBlurActive ? 1 : 0
        border.color: Theme.red

        RowLayout {
            anchors.centerIn: parent
            spacing: Math.round(6 * root.uiScale)

            Text {
                text: Notifications.privacyBlurActive ? "󰗹" : "󰈈"
                color: Notifications.privacyBlurActive ? Theme.red : Theme.muted
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
                }
            }

            Text {
                text: Notifications.streamDetected
                    ? "Blur (Auto)"
                    : (Notifications.manualPrivacyBlur ? "Blur On" : "Blur")
                color: Notifications.privacyBlurActive ? Theme.red : Theme.fg
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
                    bold: true
                }
            }
        }

        HoverHandler {
            id: blurHover
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: Notifications.toggleManualBlur()
        }
    }

    // Stream Shield Arm / Auto
    Rectangle {
        visible: Config.streamShield.enabled
        Layout.fillWidth: true
        implicitHeight: Math.round(36 * root.uiScale)
        radius: Math.round(Theme.radius * root.uiScale)
        color: StreamShield.active
            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
            : (shieldToggleHover.hovered ? Theme.muted : Theme.surface)
        border.width: StreamShield.active ? 1 : 0
        border.color: Theme.accent

        RowLayout {
            anchors.centerIn: parent
            spacing: Math.round(6 * root.uiScale)

            Text {
                text: "󰒃"
                color: StreamShield.active ? Theme.accent : Theme.muted
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
                }
            }

            Text {
                text: StreamShield.manualArmed
                    ? "Shield On"
                    : (StreamShield.active ? "Shield Auto" : "Shield")
                color: StreamShield.active ? Theme.accent : Theme.fg
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
                    bold: true
                }
            }
        }

        HoverHandler {
            id: shieldToggleHover
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: StreamShield.toggleManualArmed()
        }
    }
}
