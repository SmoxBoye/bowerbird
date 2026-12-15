import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.components

Pill {
    id: root

    interactive: true
    rightClickable: true
    highlighted: ShellState.notificationsOpen
    visible: Config.modules.notifications
        && Config.notifications.showBarPill
        && (Config.notifications.alwaysShowBarPill
            || Notifications.totalCount > 0
            || Notifications.dnd
            || Notifications.privacyBlurActive
            || ShellState.notificationsOpen)

    onClicked: ShellState.toggleNotifications()
    onRightClicked: Notifications.toggleDnd()

    TapHandler {
        acceptedButtons: Qt.MiddleButton
        onTapped: Notifications.toggleManualBlur()
    }

    Row {
        spacing: Math.round(6 * root.uiScale)

        // Subtle unread indicator dot (red if critical unread, accent otherwise)
        Rectangle {
            id: unreadDot
            visible: Notifications.unreadCount > 0 && !root.highlighted
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(6 * root.uiScale)
            height: Math.round(6 * root.uiScale)
            radius: Math.round(3 * root.uiScale)
            color: Notifications.hasUnreadCritical ? Theme.red : Theme.accent

            SequentialAnimation on opacity {
                running: root.visible && Notifications.hasUnreadCritical
                loops: Animation.Infinite
                onRunningChanged: if (!running) unreadDot.opacity = 1.0
                NumberAnimation { to: 0.25; duration: 600; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 600; easing.type: Easing.InOutSine }
            }
        }

        // Bell / DND glyph
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Notifications.dnd ? "󰂛" : "󰂚"
            color: root.highlighted
                ? Theme.bg
                : (Notifications.dnd
                    ? Theme.yellow
                    : (Notifications.hasUnreadCritical ? Theme.red : Theme.accent))
            font {
                family: Theme.fontFamily
                pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
            }
        }

        // Notification count when non-zero
        Text {
            visible: Notifications.totalCount > 0
            anchors.verticalCenter: parent.verticalCenter
            text: String(Notifications.totalCount)
            color: root.highlighted
                ? Theme.bg
                : (Notifications.hasUnreadCritical ? Theme.red : Theme.fg)
            font {
                family: Theme.fontFamily
                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                bold: true
            }
        }

        // Streaming / Privacy Blur active indicator
        Text {
            visible: Notifications.privacyBlurActive
            anchors.verticalCenter: parent.verticalCenter
            text: "󰗹"
            color: root.highlighted ? Theme.bg : Theme.red
            font {
                family: Theme.fontFamily
                pixelSize: Math.round(Theme.fontSize * root.uiScale)
            }
        }
    }
}
