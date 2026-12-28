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

    implicitWidth: Math.max(Math.round(280 * uiScale), Math.min(Math.round(420 * uiScale), card.implicitWidth))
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

    Connections {
        target: ShellState
        function onNotificationsOpenChanged() {
            if (ShellState.notificationsOpen && root.open)
                root.close();
        }
    }

    Rectangle {
        id: card
        anchors.fill: parent
        implicitWidth: contentCol.implicitWidth + Math.round(20 * root.uiScale)
        implicitHeight: contentCol.implicitHeight + Math.round(20 * root.uiScale)
        color: Theme.bg
        radius: Math.round((Theme.radius + 2) * root.uiScale)
        border.width: 1
        border.color: Privacy.criticalActive
            ? Theme.red
            : (Privacy.anyActive ? Theme.yellow : Theme.accent)
        focus: root.visible

        Keys.onEscapePressed: root.close()

        ColumnLayout {
            id: contentCol
            anchors {
                fill: parent
                margins: Math.round(10 * root.uiScale)
            }
            spacing: Math.round(6 * root.uiScale)

            // Header
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Math.round(4 * root.uiScale)
                Layout.rightMargin: Math.round(4 * root.uiScale)
                spacing: Math.round(8 * root.uiScale)

                Rectangle {
                    implicitWidth: Math.round(7 * root.uiScale)
                    implicitHeight: Math.round(7 * root.uiScale)
                    radius: Math.round(4 * root.uiScale)
                    color: Privacy.criticalActive
                        ? Theme.red
                        : (Privacy.anyActive ? Theme.yellow : Theme.accent)
                }

                Text {
                    Layout.fillWidth: true
                    text: Privacy.anyActive ? "Active Devices" : "Stream Shield"
                    color: Theme.blue
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        bold: true
                    }
                }
            }

            // Active device rows
            Repeater {
                model: root.activeRows

                Rectangle {
                    id: devRow
                    required property var modelData

                    Layout.fillWidth: true
                    implicitWidth: devRowLayout.implicitWidth + Math.round(20 * root.uiScale)
                    implicitHeight: devRowLayout.implicitHeight + Math.round(10 * root.uiScale)
                    radius: Math.round(6 * root.uiScale)
                    color: Theme.surface

                    RowLayout {
                        id: devRowLayout
                        anchors {
                            fill: parent
                            leftMargin: Math.round(10 * root.uiScale)
                            rightMargin: Math.round(8 * root.uiScale)
                            topMargin: Math.round(5 * root.uiScale)
                            bottomMargin: Math.round(5 * root.uiScale)
                        }
                        spacing: Math.round(8 * root.uiScale)

                        Text {
                            text: devRow.modelData.glyph
                            color: devRow.modelData.accent
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(1 * root.uiScale)

                            Text {
                                Layout.fillWidth: true
                                text: devRow.modelData.title
                                color: devRow.modelData.accent
                                elide: Text.ElideRight
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                    bold: true
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: devRow.modelData.apps
                                color: Theme.fg
                                elide: Text.ElideRight
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                }
                            }
                        }

                        Rectangle {
                            visible: devRow.modelData.kind === "mic"
                            implicitHeight: Math.round(24 * root.uiScale)
                            implicitWidth: muteLbl.implicitWidth + Math.round(12 * root.uiScale)
                            radius: Math.round(5 * root.uiScale)
                            color: muteHover.hovered ? Theme.muted : Theme.bg

                            Text {
                                id: muteLbl
                                anchors.centerIn: parent
                                text: Privacy.micMuted ? "Unmute" : "Mute"
                                color: Privacy.micMuted ? Theme.green : Theme.red
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Math.max(10, Theme.fontSizeSmall - 1) * root.uiScale)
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

            // Compact Stream Shield status when active/armed
            Rectangle {
                visible: StreamShield.shieldedCount > 0 || StreamShield.manualArmed
                Layout.fillWidth: true
                implicitWidth: shieldRow.implicitWidth + Math.round(20 * root.uiScale)
                implicitHeight: shieldRow.implicitHeight + Math.round(10 * root.uiScale)
                radius: Math.round(6 * root.uiScale)
                color: Theme.surface

                RowLayout {
                    id: shieldRow
                    anchors {
                        fill: parent
                        leftMargin: Math.round(10 * root.uiScale)
                        rightMargin: Math.round(10 * root.uiScale)
                        topMargin: Math.round(5 * root.uiScale)
                        bottomMargin: Math.round(5 * root.uiScale)
                    }
                    spacing: Math.round(8 * root.uiScale)

                    Text {
                        text: "󰗹"
                        color: StreamShield.shieldedCount > 0 ? Theme.accent : Theme.blue
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: StreamShield.shieldedCount > 0
                            ? ("Stream Shield · " + StreamShield.shieldedCount + " hidden")
                            : ("Stream Shield · Armed (" + StreamShield.targetMonitorsSummary + ")")
                        color: Theme.fg
                        elide: Text.ElideRight
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                        }
                    }
                }
            }

            // Divider
            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: Math.round(2 * root.uiScale)
                implicitHeight: 1
                color: Theme.muted
                opacity: 0.4
            }

            // History button -> closes popup and opens sidebar with Device History expanded
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.round(30 * root.uiScale)
                radius: Math.round(6 * root.uiScale)
                color: historyBtnHover.hovered ? Theme.surface : "transparent"

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: Math.round(8 * root.uiScale)
                        rightMargin: Math.round(8 * root.uiScale)
                    }
                    spacing: Math.round(8 * root.uiScale)

                    Text {
                        text: "󰋚"
                        color: historyBtnHover.hovered ? Theme.accent : Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: Config.privacy.showHistory ? "History" : "Open Sidebar"
                        color: historyBtnHover.hovered ? Theme.accent : Theme.fg
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                            bold: true
                        }
                    }

                    Rectangle {
                        visible: Config.privacy.showHistory && Privacy.historyCount > 0
                        implicitHeight: Math.round(18 * root.uiScale)
                        implicitWidth: histBadgeTxt.implicitWidth + Math.round(10 * root.uiScale)
                        radius: Math.round(9 * root.uiScale)
                        color: historyBtnHover.hovered ? Theme.bg : Theme.surface

                        Text {
                            id: histBadgeTxt
                            anchors.centerIn: parent
                            text: String(Privacy.historyCount)
                            color: Theme.muted
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Math.max(10, Theme.fontSizeSmall - 1) * root.uiScale)
                                bold: true
                            }
                        }
                    }

                    Text {
                        text: "󰅂"
                        color: historyBtnHover.hovered ? Theme.accent : Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        }
                    }
                }

                HoverHandler {
                    id: historyBtnHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: {
                        root.close();
                        Qt.callLater(() => {
                            if (Config.privacy.showHistory)
                                ShellState.openPrivacyHistory();
                            else
                                ShellState.openNotifications();
                        });
                    }
                }
            }
        }
    }
}
