import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.UPower
import qs.config
import qs.services
import qs.components

PanelWindow {
    id: root

    required property PanelWindow panelWindow
    property real uiScale: 1.0

    property Item anchorItem: null
    property real anchorCenterX: 0
    property bool grabbingFocus: false

    readonly property bool isBottomBar: Config.bar.position === "bottom"

    visible: ShellState.powerPopupOpen && anchorItem !== null
    screen: panelWindow ? panelWindow.screen : null
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: !visible
        ? WlrKeyboardFocus.None
        : (grabbingFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)
    WlrLayershell.namespace: "bowerbird-power-popup"
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function openFor(anchor) {
        if (!anchor)
            return;
        if (ShellState.powerPopupOpen) {
            close();
            return;
        }
        ShellState.closeOverlays();
        anchorItem = anchor;
        const mapped = anchor.mapToItem(null, anchor.width / 2, 0);
        anchorCenterX = mapped ? mapped.x : 0;
        grabbingFocus = true;
        ShellState.powerPopupOpen = true;
        releaseFocusGrabTimer.restart();
        card.forceActiveFocus();
        Qt.callLater(() => card.forceActiveFocus());
    }

    function close() {
        releaseFocusGrabTimer.stop();
        grabbingFocus = false;
        if (ShellState.powerPopupOpen)
            ShellState.powerPopupOpen = false;
        anchorItem = null;
    }

    Timer {
        id: releaseFocusGrabTimer
        interval: 60
        repeat: false
        onTriggered: root.grabbingFocus = false
    }

    Connections {
        target: ShellState
        function onPowerPopupOpenChanged() {
            if (!ShellState.powerPopupOpen)
                root.close();
        }
    }

    HyprlandFocusGrab {
        active: root.visible
        windows: [root]
        onCleared: root.close()
    }

    // Full-screen transparent backdrop: click anywhere outside card to close
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onPressed: root.close()
    }

    Rectangle {
        id: card
        readonly property int edgeMargin: Math.round(8 * root.uiScale)
        readonly property int barOffset: (root.panelWindow ? root.panelWindow.height : Math.round(Theme.barHeight * root.uiScale))
            + Math.round(6 * root.uiScale)

        width: Math.min(parent.width - edgeMargin * 2, Math.round(356 * root.uiScale))
        height: contentCol.implicitHeight + Math.round(24 * root.uiScale)
        x: Math.round(Math.max(edgeMargin, Math.min(root.anchorCenterX - width / 2, Math.max(edgeMargin, root.width - width - edgeMargin))))
        anchors {
            bottom: root.isBottomBar ? parent.bottom : undefined
            bottomMargin: root.isBottomBar ? barOffset : 0
            top: root.isBottomBar ? undefined : parent.top
            topMargin: root.isBottomBar ? 0 : barOffset
        }
        color: Theme.bg
        radius: Math.round((Theme.radius + 4) * root.uiScale)
        border.width: 1
        border.color: Theme.muted
        focus: root.visible

        Keys.onEscapePressed: root.close()

        // Absorb clicks on card padding so they don't hit the dismiss backdrop
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        ColumnLayout {
            id: contentCol
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: Math.round(12 * root.uiScale)
            }
            spacing: Math.round(10 * root.uiScale)

            // --- 1. Battery Summary Header ---
            Rectangle {
                visible: Power.hasLaptopBattery
                Layout.fillWidth: true
                implicitHeight: batHeaderRow.implicitHeight + Math.round(18 * root.uiScale)
                radius: Math.round(Theme.radius * root.uiScale)
                color: Theme.surface

                RowLayout {
                    id: batHeaderRow
                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                        leftMargin: Math.round(12 * root.uiScale)
                        rightMargin: Math.round(12 * root.uiScale)
                    }
                    spacing: Math.round(12 * root.uiScale)

                    Text {
                        text: Power.laptopIcon
                        color: Power.laptopLow
                            ? Theme.red
                            : ((Power.laptopCharging || Power.laptopFull)
                                ? Theme.green
                                : (Power.laptopPercent <= 35 ? Theme.yellow : Theme.blue))
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 12) * root.uiScale)
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(2 * root.uiScale)

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(8 * root.uiScale)

                            Text {
                                text: Power.laptopLabel
                                color: Power.laptopLow
                                    ? Theme.red
                                    : ((Power.laptopCharging || Power.laptopFull) ? Theme.green : Theme.fg)
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round((Theme.fontSize + 4) * root.uiScale)
                                    bold: true
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: Power.laptopStatusDetail
                                color: Theme.muted
                                elide: Text.ElideRight
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                    bold: true
                                }
                            }
                        }

                        RowLayout {
                            visible: Power.laptopWattsLabel.length > 0 || Power.laptopHealthPercent > 0
                            Layout.fillWidth: true
                            spacing: Math.round(10 * root.uiScale)

                            Text {
                                visible: Power.laptopWattsLabel.length > 0
                                text: (Power.laptopCharging ? "󱐋 +" : "󱐋 ") + Power.laptopWattsLabel
                                color: Power.laptopCharging ? Theme.green : Theme.yellow
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                }
                            }

                            Text {
                                visible: Power.laptopHealthPercent > 0
                                text: "Health " + Power.laptopHealthPercent + "%"
                                color: Theme.muted
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                }
                            }
                        }
                    }
                }
            }

            // --- 2. Power Mode Selector (Power Saver / Normal / Performance) ---
            ColumnLayout {
                visible: Power.powerProfilesAvailable
                Layout.fillWidth: true
                spacing: Math.round(5 * root.uiScale)

                Text {
                    text: "Power Mode"
                    color: Theme.muted
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                        bold: true
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(38 * root.uiScale)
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
                                    { profile: PowerProfile.PowerSaver, label: "Saver", icon: "󰌪", tone: "green" },
                                    { profile: PowerProfile.Balanced, label: "Normal", icon: "󰾅", tone: "accent" },
                                    { profile: PowerProfile.Performance, label: "Perf", icon: "󰓅", tone: "red" }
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

                                Row {
                                    anchors.centerIn: parent
                                    spacing: Math.round(6 * root.uiScale)

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modeBtn.modelData.icon
                                        color: modeBtn.selected ? modeBtn.accentColor : Theme.muted
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modeBtn.modelData.label
                                        color: modeBtn.selected ? modeBtn.accentColor : Theme.fg
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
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

            // --- 3. Screen Brightness Slider ---
            ColumnLayout {
                visible: Brightness.available
                Layout.fillWidth: true
                spacing: Math.round(4 * root.uiScale)

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: Brightness.iconGlyph + "  Brightness"
                        color: Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                            bold: true
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: Brightness.percent + "%"
                        color: Theme.fg
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                            bold: true
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(32 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: Theme.surface

                    SliderTrack {
                        anchors {
                            left: parent.left
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                            leftMargin: Math.round(12 * root.uiScale)
                            rightMargin: Math.round(12 * root.uiScale)
                        }
                        uiScale: root.uiScale
                        ratio: Brightness.ratio
                        accentColor: Theme.yellow
                        trackColor: Theme.bg
                        wheelEnabled: true
                        onValueDragged: newRatio => Brightness.setRatio(newRatio)
                        onWheelStepped: (dir, fine) => Brightness.adjust(dir * (fine ? 2 : 5))
                    }
                }
            }

            // --- 4. Keep Awake (Caffeine / Idle Inhibitor) ---
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.round(36 * root.uiScale)
                radius: Math.round(Theme.radius * root.uiScale)
                color: ShellState.caffeineActive
                    ? Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.16)
                    : (cafHover.hovered ? Theme.muted : Theme.surface)
                border.width: ShellState.caffeineActive ? 1 : 0
                border.color: Theme.yellow

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: Math.round(12 * root.uiScale)
                        rightMargin: Math.round(12 * root.uiScale)
                    }
                    spacing: Math.round(8 * root.uiScale)

                    Text {
                        text: ShellState.caffeineActive ? "󰅶" : "󰛊"
                        color: ShellState.caffeineActive ? Theme.yellow : Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Keep Awake"
                        color: ShellState.caffeineActive ? Theme.yellow : Theme.fg
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            bold: true
                        }
                    }

                    Text {
                        text: ShellState.caffeineActive ? "On" : "Off"
                        color: ShellState.caffeineActive ? Theme.yellow : Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                            bold: true
                        }
                    }
                }

                HoverHandler {
                    id: cafHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: ShellState.toggleCaffeine()
                }
            }
        }
    }
}
