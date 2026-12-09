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

    visible: open && anchorItem !== null && Privacy.anyActive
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
        border.color: Privacy.criticalActive ? Theme.red : Theme.yellow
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
                    color: Privacy.criticalActive ? Theme.red : Theme.yellow
                }

                Text {
                    Layout.fillWidth: true
                    text: "Active Capture"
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
        }
    }
}
