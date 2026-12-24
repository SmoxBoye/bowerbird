import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.config
import qs.services

ColumnLayout {
    id: root

    property real uiScale: 1.0

    spacing: Math.round(8 * uiScale)

    RowLayout {
        Layout.fillWidth: true
        spacing: Math.round(8 * root.uiScale)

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

    // Power Mode selector (Power Saver / Normal / Performance)
    Rectangle {
        visible: Power.powerProfilesAvailable
        Layout.fillWidth: true
        implicitHeight: Math.round(36 * root.uiScale)
        radius: Math.round(Theme.radius * root.uiScale)
        color: Theme.surface

        RowLayout {
            anchors {
                fill: parent
                margins: Math.round(3 * root.uiScale)
            }
            spacing: Math.round(4 * root.uiScale)

            Repeater {
                model: Power.hasPerformanceProfile
                    ? [
                        { profile: PowerProfile.PowerSaver, label: "Power Saver", icon: "󰌪", tone: "green" },
                        { profile: PowerProfile.Balanced, label: "Normal", icon: "󰾅", tone: "accent" },
                        { profile: PowerProfile.Performance, label: "Performance", icon: "󰓅", tone: "red" }
                    ]
                    : [
                        { profile: PowerProfile.PowerSaver, label: "Power Saver", icon: "󰌪", tone: "green" },
                        { profile: PowerProfile.Balanced, label: "Normal", icon: "󰾅", tone: "accent" }
                    ]

                Rectangle {
                    id: modeBtn
                    required property var modelData

                    readonly property bool selected: Power.powerProfile === modelData.profile
                    readonly property color accentColor: modelData.tone === "green"
                        ? Theme.green
                        : (modelData.tone === "red" ? Theme.red : Theme.accent)

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Math.max(4, Math.round((Theme.radius - 2) * root.uiScale))
                    color: selected
                        ? Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.18)
                        : (modeHover.hovered ? Theme.muted : "transparent")
                    border.width: selected ? 1 : 0
                    border.color: accentColor

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: Math.round(5 * root.uiScale)

                        Text {
                            text: modeBtn.modelData.icon
                            color: modeBtn.selected ? modeBtn.accentColor : Theme.muted
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            }
                        }

                        Text {
                            text: modeBtn.modelData.label
                            color: modeBtn.selected ? modeBtn.accentColor : Theme.fg
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round((Theme.fontSize - 1) * root.uiScale)
                                bold: modeBtn.selected
                            }
                        }
                    }

                    HoverHandler {
                        id: modeHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: Power.setPowerProfile(modeBtn.modelData.profile)
                    }
                }
            }
        }
    }
}
