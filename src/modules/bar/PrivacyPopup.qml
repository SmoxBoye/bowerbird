import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.config
import qs.services

PopupWindow {
    id: root

    required property PanelWindow panelWindow
    property real uiScale: 1.0
    property Item anchorItem: null
    property bool open: false

    readonly property bool isBottomBar: Config.bar.position === "bottom"

    visible: open && anchorItem !== null && (Privacy.anyActive || StreamShield.manualArmed || StreamShield.shieldedCount > 0)
    color: "transparent"

    anchor {
        window: root.panelWindow
        item: root.anchorItem
        edges: root.isBottomBar ? Edges.Top : Edges.Bottom
        gravity: root.isBottomBar ? Edges.Top : Edges.Bottom
        margins.top: root.isBottomBar ? 0 : Math.round(8 * root.uiScale)
        margins.bottom: root.isBottomBar ? Math.round(8 * root.uiScale) : 0
        adjustment: PopupAdjustment.Slide | PopupAdjustment.Flip
    }

    implicitWidth: Math.max(Math.round(300 * uiScale), Math.min(Math.round(460 * uiScale), card.implicitWidth))
    implicitHeight: Math.max(Math.round(48 * uiScale), card.implicitHeight)

    function toggle(anchor) {
        if (open) {
            close();
            return;
        }
        anchorItem = anchor;
        open = true;
    }

    function close() {
        open = false;
        anchorItem = null;
    }

    readonly property var activeRows: {
        const rows = [];
        if (Privacy.cameraActive) {
            rows.push({
                kind: "camera",
                glyph: "󰄀",
                title: "Webcam",
                apps: Privacy.cameraApps.join(", "),
                accent: Theme.red
            });
        }
        if (Privacy.screenActive) {
            rows.push({
                kind: "screen",
                glyph: "󰍹",
                title: "Screen Share / Recording",
                apps: Privacy.screenApps.join(", "),
                accent: Theme.red
            });
        }
        if (Privacy.remoteDesktopActive) {
            rows.push({
                kind: "remote",
                glyph: "󰢹",
                title: "Remote Desktop",
                apps: Privacy.remoteDesktopApps.join(", "),
                accent: Theme.red
            });
        }
        if (Privacy.micActive) {
            rows.push({
                kind: "mic",
                glyph: Privacy.micMuted ? "󰍭" : "󰍬",
                title: Privacy.micMuted ? "Microphone (Muted)" : "Microphone",
                apps: Privacy.micApps.join(", "),
                accent: Privacy.micMuted ? Theme.yellow : Theme.red
            });
        }
        if (Privacy.audioCaptureActive) {
            rows.push({
                kind: "audio",
                glyph: "󰕾",
                title: "System Audio Capture",
                apps: Privacy.audioCaptureApps.join(", "),
                accent: Theme.yellow
            });
        }
        return rows;
    }

    HyprlandFocusGrab {
        active: root.visible
        windows: [root]
        onCleared: root.close()
    }

    Rectangle {
        id: card
        anchors.fill: parent
        implicitWidth: contentCol.implicitWidth + Math.round(24 * root.uiScale)
        implicitHeight: contentCol.implicitHeight + Math.round(24 * root.uiScale)
        color: Theme.bg
        radius: Math.round((Theme.radius + 2) * root.uiScale)
        border.width: 1
        border.color: Privacy.criticalActive ? Theme.red : (Privacy.anyActive ? Theme.yellow : Theme.accent)
        focus: root.visible

        Keys.onEscapePressed: root.close()

        ColumnLayout {
            id: contentCol
            anchors {
                fill: parent
                margins: Math.round(12 * root.uiScale)
            }
            spacing: Math.round(8 * root.uiScale)

            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(8 * root.uiScale)

                Rectangle {
                    implicitWidth: Math.round(8 * root.uiScale)
                    implicitHeight: Math.round(8 * root.uiScale)
                    radius: Math.round(4 * root.uiScale)
                    color: Privacy.criticalActive ? Theme.red : (Privacy.anyActive ? Theme.yellow : Theme.accent)
                }

                Text {
                    Layout.fillWidth: true
                    text: Privacy.anyActive ? "Active Capture" : "Stream Shield"
                    color: Theme.blue
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                        bold: true
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.muted
                opacity: 0.45
            }

            Repeater {
                model: root.activeRows

                Rectangle {
                    id: rowItem
                    required property var modelData

                    Layout.fillWidth: true
                    implicitHeight: rowContent.implicitHeight + Math.round(14 * root.uiScale)
                    implicitWidth: rowContent.implicitWidth + Math.round(20 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: Theme.surface

                    RowLayout {
                        id: rowContent
                        anchors {
                            fill: parent
                            leftMargin: Math.round(10 * root.uiScale)
                            rightMargin: Math.round(10 * root.uiScale)
                            topMargin: Math.round(7 * root.uiScale)
                            bottomMargin: Math.round(7 * root.uiScale)
                        }
                        spacing: Math.round(10 * root.uiScale)

                        Text {
                            text: rowItem.modelData.glyph
                            color: rowItem.modelData.accent
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round((Theme.fontSize + 4) * root.uiScale)
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(2 * root.uiScale)

                            Text {
                                Layout.fillWidth: true
                                text: rowItem.modelData.title
                                color: rowItem.modelData.accent
                                elide: Text.ElideRight
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                    bold: true
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: rowItem.modelData.apps
                                color: Theme.fg
                                elide: Text.ElideRight
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                }
                            }
                        }

                        // Quick mic mute toggle right inside the Microphone row
                        Rectangle {
                            visible: rowItem.modelData.kind === "mic"
                            implicitHeight: Math.round(28 * root.uiScale)
                            implicitWidth: muteBtnLabel.implicitWidth + Math.round(16 * root.uiScale)
                            radius: Math.round(Theme.radius * root.uiScale)
                            color: muteHover.hovered ? Theme.muted : Theme.bg

                            Text {
                                id: muteBtnLabel
                                anchors.centerIn: parent
                                text: Privacy.micMuted ? "Unmute" : "Mute"
                                color: Privacy.micMuted ? Theme.green : Theme.red
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                    bold: true
                                }
                            }

                            HoverHandler {
                                id: muteHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            TapHandler {
                                acceptedButtons: Qt.LeftButton
                                onTapped: Privacy.toggleMicMute()
                            }
                        }
                    }
                }
            }

            // Stream Shield (window no_screen_share guard per streaming monitor)
            Rectangle {
                visible: Config.streamShield.enabled
                Layout.fillWidth: true
                implicitHeight: shieldCol.implicitHeight + Math.round(16 * root.uiScale)
                implicitWidth: shieldCol.implicitWidth + Math.round(20 * root.uiScale)
                radius: Math.round(Theme.radius * root.uiScale)
                color: Theme.surface
                border.width: StreamShield.shieldedCount > 0 ? 1 : 0
                border.color: Theme.accent

                ColumnLayout {
                    id: shieldCol
                    anchors {
                        fill: parent
                        leftMargin: Math.round(10 * root.uiScale)
                        rightMargin: Math.round(10 * root.uiScale)
                        topMargin: Math.round(8 * root.uiScale)
                        bottomMargin: Math.round(8 * root.uiScale)
                    }
                    spacing: Math.round(7 * root.uiScale)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(8 * root.uiScale)

                        Text {
                            text: "󰗹"
                            color: StreamShield.active ? Theme.accent : Theme.muted
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round((Theme.fontSize + 3) * root.uiScale)
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(1 * root.uiScale)

                            Text {
                                Layout.fillWidth: true
                                text: StreamShield.shieldedCount > 0
                                    ? ("Stream Shield · " + StreamShield.shieldedCount + " hidden")
                                    : (StreamShield.active ? "Stream Shield (Active)" : "Stream Shield (Standby)")
                                color: StreamShield.active ? Theme.accent : Theme.fg
                                elide: Text.ElideRight
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                    bold: true
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: "Monitors: " + StreamShield.targetMonitorsSummary
                                color: Theme.muted
                                elide: Text.ElideRight
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                }
                            }
                        }

                        Rectangle {
                            implicitHeight: Math.round(26 * root.uiScale)
                            implicitWidth: armLbl.implicitWidth + Math.round(14 * root.uiScale)
                            radius: Math.round(6 * root.uiScale)
                            color: StreamShield.manualArmed
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2)
                                : (armHover.hovered ? Theme.muted : Theme.bg)
                            border.width: StreamShield.manualArmed ? 1 : 0
                            border.color: Theme.accent

                            Text {
                                id: armLbl
                                anchors.centerIn: parent
                                text: StreamShield.manualArmed ? "Armed" : "Auto"
                                color: StreamShield.manualArmed ? Theme.accent : Theme.fg
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                    bold: true
                                }
                            }

                            HoverHandler {
                                id: armHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            TapHandler {
                                acceptedButtons: Qt.LeftButton
                                onTapped: StreamShield.toggleManualArmed()
                            }
                        }
                    }

                    // Clickable monitor chips to pick which monitor(s) are streaming screens
                    Flow {
                        Layout.fillWidth: true
                        spacing: Math.round(6 * root.uiScale)

                        Repeater {
                            model: Workspaces.sortedMonitors()

                            Rectangle {
                                id: monChip
                                required property var modelData
                                readonly property string monName: modelData ? modelData.name : ""
                                readonly property bool pinned: StreamShield.isMonitorExplicitlyPinned(monName)
                                readonly property bool targeted: StreamShield.isMonitorTargeted(monName)

                                implicitHeight: Math.round(24 * root.uiScale)
                                implicitWidth: monChipTxt.implicitWidth + Math.round(14 * root.uiScale)
                                radius: Math.round(5 * root.uiScale)
                                color: pinned
                                    ? Theme.accent
                                    : (targeted ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18) : (monHover.hovered ? Theme.muted : Theme.bg))
                                border.width: (!pinned && targeted) ? 1 : 0
                                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55)

                                Text {
                                    id: monChipTxt
                                    anchors.centerIn: parent
                                    text: monChip.monName
                                    color: monChip.pinned ? Theme.bg : (monChip.targeted ? Theme.accent : Theme.fg)
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                        bold: monChip.pinned || monChip.targeted
                                    }
                                }

                                HoverHandler {
                                    id: monHover
                                    cursorShape: Qt.PointingHandCursor
                                }

                                TapHandler {
                                    acceptedButtons: Qt.LeftButton
                                    onTapped: StreamShield.toggleMonitor(monChip.monName)
                                }
                            }
                        }

                        // Reset back to Auto when user has pinned specific monitor(s)
                        Rectangle {
                            visible: StreamShield.pinnedMonitors.length > 0
                            implicitHeight: Math.round(24 * root.uiScale)
                            implicitWidth: resetAutoTxt.implicitWidth + Math.round(12 * root.uiScale)
                            radius: Math.round(5 * root.uiScale)
                            color: resetAutoHover.hovered ? Theme.muted : Theme.bg

                            Text {
                                id: resetAutoTxt
                                anchors.centerIn: parent
                                text: "Reset"
                                color: Theme.muted
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                }
                            }

                            HoverHandler {
                                id: resetAutoHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            TapHandler {
                                acceptedButtons: Qt.LeftButton
                                onTapped: StreamShield.clearPinnedMonitors()
                            }
                        }
                    }

                    // List currently shielded windows
                    Repeater {
                        model: StreamShield.shieldedWindows

                        RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: Math.round(6 * root.uiScale)

                            Text {
                                text: "•"
                                color: Theme.accent
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                    bold: true
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.ruleName + " (" + modelData.monitorName + ")"
                                color: Theme.fg
                                elide: Text.ElideRight
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
