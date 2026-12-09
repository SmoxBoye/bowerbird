import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.services

Scope {
    id: root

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

    // 1. Periodic non-focus-stealing quip banner at top-center of focused screen
    PanelWindow {
        id: bannerWindow

        property ShellScreen activeScreen: root.findTargetScreen()
        readonly property string monitorName: activeScreen ? activeScreen.name : ""
        readonly property real uiScale: Theme.scaleForScreen(activeScreen, monitorName)

        visible: Bedtime.bannerVisible
        screen: activeScreen
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "bowerbird-bedtime-banner"
        exclusionMode: ExclusionMode.Ignore

        anchors.top: true
        margins.top: Math.round(14 * uiScale)
        color: "transparent"

        implicitWidth: Math.max(1, bannerCard.implicitWidth)
        implicitHeight: Math.max(1, bannerCard.implicitHeight)

        Connections {
            target: Bedtime
            function onBannerVisibleChanged() {
                if (Bedtime.bannerVisible)
                    bannerWindow.activeScreen = root.findTargetScreen();
            }
        }

        Rectangle {
            id: bannerCard
            anchors.fill: parent
            implicitWidth: bannerRow.implicitWidth + Math.round(28 * bannerWindow.uiScale)
            implicitHeight: bannerRow.implicitHeight + Math.round(20 * bannerWindow.uiScale)
            radius: Math.round((Theme.radius + 4) * bannerWindow.uiScale)
            color: Theme.bg
            border.width: Math.max(1, Math.round(2 * bannerWindow.uiScale))
            border.color: Bedtime.lowHealth ? Theme.red : Theme.yellow

            RowLayout {
                id: bannerRow
                anchors {
                    fill: parent
                    leftMargin: Math.round(14 * bannerWindow.uiScale)
                    rightMargin: Math.round(14 * bannerWindow.uiScale)
                    topMargin: Math.round(10 * bannerWindow.uiScale)
                    bottomMargin: Math.round(10 * bannerWindow.uiScale)
                }
                spacing: Math.round(12 * bannerWindow.uiScale)

                Text {
                    text: "󰒲"
                    color: Bedtime.lowHealth ? Theme.red : Theme.yellow
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 6) * bannerWindow.uiScale)
                    }
                }

                ColumnLayout {
                    spacing: Math.round(2 * bannerWindow.uiScale)

                    Text {
                        text: (Bedtime.lowHealth ? "GO TO BED  ·  " : "BEDTIME  ·  ") + Bedtime.currentTimeLabel
                        color: Bedtime.lowHealth ? Theme.red : Theme.yellow
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * bannerWindow.uiScale)
                            bold: true
                        }
                    }

                    Text {
                        Layout.maximumWidth: Math.round(520 * bannerWindow.uiScale)
                        wrapMode: Text.WordWrap
                        text: Bedtime.currentQuip
                        color: Theme.fg
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 1) * bannerWindow.uiScale)
                            bold: true
                        }
                    }
                }

                Rectangle {
                    Layout.leftMargin: Math.round(6 * bannerWindow.uiScale)
                    implicitHeight: Math.round(28 * bannerWindow.uiScale)
                    implicitWidth: snoozeTxt.implicitWidth + Math.round(16 * bannerWindow.uiScale)
                    radius: Math.round(6 * bannerWindow.uiScale)
                    color: snoozeHover.hovered ? Theme.muted : Theme.surface

                    Text {
                        id: snoozeTxt
                        anchors.centerIn: parent
                        text: "Snooze " + Config.bedtime.snoozeMinutes + "m"
                        color: Theme.fg
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * bannerWindow.uiScale)
                            bold: true
                        }
                    }

                    HoverHandler {
                        id: snoozeHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: Bedtime.snooze()
                    }
                }
            }
        }
    }

    // 2. Periodic click-through screen-edge pulse after 23:00 (a few seconds every few minutes)
    Variants {
        model: Bedtime.vignetteVisible ? Quickshell.screens : []

        PanelWindow {
            id: vignetteWindow
            required property ShellScreen modelData

            readonly property real uiScale: Theme.scaleForScreen(modelData, modelData ? modelData.name : "")
            readonly property int edgeSize: Math.round(44 * uiScale)

            screen: modelData
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.namespace: "bowerbird-bedtime-vignette"
            exclusionMode: ExclusionMode.Ignore
            mask: Region {}

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            color: "transparent"

            Item {
                id: pulseRoot
                anchors.fill: parent
                opacity: 0.0

                SequentialAnimation on opacity {
                    running: Bedtime.vignetteVisible
                    loops: Animation.Infinite
                    NumberAnimation {
                        to: 0.36
                        duration: 950
                        easing.type: Easing.InOutSine
                    }
                    NumberAnimation {
                        to: 0.06
                        duration: 950
                        easing.type: Easing.InOutSine
                    }
                }

                // Top edge glow
                Rectangle {
                    anchors { top: parent.top; left: parent.left; right: parent.right }
                    height: vignetteWindow.edgeSize
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Theme.red }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                // Bottom edge glow
                Rectangle {
                    anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                    height: vignetteWindow.edgeSize
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 1.0; color: Theme.red }
                    }
                }

                // Left edge glow
                Rectangle {
                    anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
                    width: vignetteWindow.edgeSize
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Theme.red }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                // Right edge glow
                Rectangle {
                    anchors { top: parent.top; bottom: parent.bottom; right: parent.right }
                    width: vignetteWindow.edgeSize
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 1.0; color: Theme.red }
                    }
                }
            }
        }
    }
}
