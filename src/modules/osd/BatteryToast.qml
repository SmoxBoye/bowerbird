import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.services

PanelWindow {
    id: root

    property ShellScreen activeScreen: findTargetScreen()
    readonly property string monitorName: activeScreen ? activeScreen.name : ""
    readonly property real uiScale: Theme.scaleForScreen(activeScreen, monitorName)

    readonly property var alert: Power.activeAlert
    readonly property bool isFinal: !!(alert && alert.tier === "final")
    readonly property bool isCritical: !!(alert && alert.critical)
    readonly property color accentColor: isCritical ? Theme.red : Theme.yellow

    function findTargetScreen() {
        const focusedName = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
        const screens = Quickshell.screens;
        if (focusedName) {
            for (let i = 0; i < screens.length; i++) {
                if (screens[i] && screens[i].name === focusedName)
                    return screens[i];
            }
        }
        return screens.length > 0 ? screens[0] : null;
    }

    visible: Power.alertVisible && !ShellState.locked && activeScreen !== null
    screen: activeScreen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "bowerbird-battery-toast"
    exclusionMode: ExclusionMode.Ignore

    anchors.top: true
    // Offset cleanly below bedtime banner if both happen to show simultaneously
    margins.top: Math.round((Bedtime.bannerVisible ? 120 : 18) * uiScale)
    color: "transparent"

    implicitWidth: Math.max(1, card.implicitWidth)
    implicitHeight: Math.max(1, card.implicitHeight)

    Connections {
        target: Power
        function onAlertVisibleChanged() {
            if (Power.alertVisible)
                root.activeScreen = root.findTargetScreen();
        }
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            root.activeScreen = root.findTargetScreen();
        }
    }

    Rectangle {
        id: card
        anchors.fill: parent
        implicitWidth: row.implicitWidth + Math.round(36 * root.uiScale)
        implicitHeight: row.implicitHeight + Math.round(26 * root.uiScale)
        radius: Math.round((Theme.radius + 6) * root.uiScale)
        color: Theme.bg
        border.width: Math.max(2, Math.round((root.isFinal ? 3 : 2) * root.uiScale))
        border.color: root.accentColor

        SequentialAnimation on border.color {
            running: root.visible && root.isFinal
            loops: Animation.Infinite
            onRunningChanged: if (!running) card.border.color = Qt.binding(() => root.accentColor)
            ColorAnimation { to: Theme.yellow; duration: 320 }
            ColorAnimation { to: Theme.red; duration: 320 }
        }

        TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: Power.dismissAlert()
        }

        RowLayout {
            id: row
            anchors {
                fill: parent
                leftMargin: Math.round(18 * root.uiScale)
                rightMargin: Math.round(18 * root.uiScale)
                topMargin: Math.round(13 * root.uiScale)
                bottomMargin: Math.round(13 * root.uiScale)
            }
            spacing: Math.round(16 * root.uiScale)

            Text {
                id: toastIcon
                text: root.alert ? root.alert.glyph : "󰁺"
                color: root.accentColor
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round((Theme.fontSize + 14) * root.uiScale)
                }

                SequentialAnimation on opacity {
                    running: root.visible && root.isCritical
                    loops: Animation.Infinite
                    onRunningChanged: if (!running) toastIcon.opacity = 1.0
                    NumberAnimation { to: 0.25; duration: root.isFinal ? 300 : 550; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0; duration: root.isFinal ? 300 : 550; easing.type: Easing.InOutSine }
                }
            }

            ColumnLayout {
                spacing: Math.round(4 * root.uiScale)

                Text {
                    text: root.alert
                        ? ((root.alert.etaText
                                ? (root.alert.etaText + "  ·  ")
                                : (root.isFinal
                                    ? "FINAL WARNING  ·  "
                                    : (root.isCritical ? "CRITICAL BATTERY  ·  " : "LOW BATTERY  ·  ")))
                            + root.alert.name.toUpperCase() + "  ·  " + root.alert.percent + "%")
                        : ""
                    textFormat: Text.PlainText
                    color: root.accentColor
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                        bold: true
                    }
                }

                Text {
                    Layout.maximumWidth: Math.round(620 * root.uiScale)
                    wrapMode: Text.WordWrap
                    text: root.alert ? root.alert.quip : ""
                    textFormat: Text.PlainText
                    color: Theme.fg
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 6) * root.uiScale)
                        bold: true
                    }
                }
            }

            Rectangle {
                Layout.leftMargin: Math.round(8 * root.uiScale)
                implicitHeight: Math.round(36 * root.uiScale)
                implicitWidth: dismissLabel.implicitWidth + Math.round(22 * root.uiScale)
                radius: Math.round(Theme.radius * root.uiScale)
                color: dismissHover.hovered ? Theme.muted : Theme.surface

                Text {
                    id: dismissLabel
                    anchors.centerIn: parent
                    text: "Dismiss"
                    color: Theme.fg
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                        bold: true
                    }
                }

                HoverHandler {
                    id: dismissHover
                    cursorShape: Qt.PointingHandCursor
                }
            }
        }
    }
}
