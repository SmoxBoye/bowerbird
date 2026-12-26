import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services

Rectangle {
    id: root

    property real uiScale: 1.0
    property bool shieldExpanded: false

    readonly property bool showShieldDetails: shieldExpanded
        || StreamShield.streamDetected
        || StreamShield.manualArmed
        || StreamShield.shieldedCount > 0

    readonly property var activeCaptureRows: {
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

    visible: Privacy.anyActive || Config.streamShield.enabled
    implicitHeight: privacyCol.implicitHeight + Math.round(16 * uiScale)
    radius: Math.round(Theme.radius * uiScale)
    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
    border.width: 1
    border.color: Privacy.criticalActive
        ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.7)
        : (StreamShield.shieldedCount > 0
            ? Theme.accent
            : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.4))

    ColumnLayout {
        id: privacyCol
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: Math.round(8 * root.uiScale)
        }
        spacing: Math.round(6 * root.uiScale)

        // Active capture rows (Webcam, Screen Share, Mic + Mute, Remote Desktop, Audio Capture)
        Repeater {
            model: root.activeCaptureRows

            Rectangle {
                id: capRow
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: capRowLayout.implicitHeight + Math.round(10 * root.uiScale)
                radius: Math.round(6 * root.uiScale)
                color: Theme.bg

                RowLayout {
                    id: capRowLayout
                    anchors {
                        fill: parent
                        leftMargin: Math.round(10 * root.uiScale)
                        rightMargin: Math.round(8 * root.uiScale)
                        topMargin: Math.round(5 * root.uiScale)
                        bottomMargin: Math.round(5 * root.uiScale)
                    }
                    spacing: Math.round(8 * root.uiScale)

                    Text {
                        text: capRow.modelData.glyph
                        color: capRow.modelData.accent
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
                            text: capRow.modelData.title
                            color: capRow.modelData.accent
                            elide: Text.ElideRight
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                bold: true
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: capRow.modelData.apps
                            textFormat: Text.PlainText
                            color: Theme.fg
                            elide: Text.ElideRight
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                            }
                        }
                    }

                    Rectangle {
                        visible: capRow.modelData.kind === "mic"
                        implicitHeight: Math.round(26 * root.uiScale)
                        implicitWidth: micMuteLbl.implicitWidth + Math.round(14 * root.uiScale)
                        radius: Math.round(5 * root.uiScale)
                        color: micMuteHover.hovered ? Theme.muted : Theme.surface

                        Text {
                            id: micMuteLbl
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
                            id: micMuteHover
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

        // Stream Shield summary header (click to expand monitor picker when idle)
        Item {
            visible: Config.streamShield.enabled
            Layout.fillWidth: true
            implicitHeight: shieldHeaderRow.implicitHeight + Math.round(4 * root.uiScale)

            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
                acceptedButtons: Qt.LeftButton
                onTapped: root.shieldExpanded = !root.shieldExpanded
            }

            RowLayout {
                id: shieldHeaderRow
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    leftMargin: Math.round(4 * root.uiScale)
                    rightMargin: Math.round(4 * root.uiScale)
                }
                spacing: Math.round(8 * root.uiScale)

                Text {
                    text: "󰗹"
                    color: StreamShield.active ? Theme.accent : Theme.muted
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: StreamShield.shieldedCount > 0
                        ? ("Stream Shield · " + StreamShield.shieldedCount + " hidden")
                        : ("Stream Shield · " + StreamShield.targetMonitorsSummary)
                    color: StreamShield.active ? Theme.accent : Theme.fg
                    elide: Text.ElideRight
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        bold: StreamShield.active
                    }
                }

                Text {
                    text: root.showShieldDetails ? "▴" : "▾"
                    color: Theme.muted
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                        bold: true
                    }
                }
            }
        }

        // Monitor selector chips (shown when expanded or while streaming/armed)
        Flow {
            visible: Config.streamShield.enabled && root.showShieldDetails
            Layout.fillWidth: true
            Layout.leftMargin: Math.round(4 * root.uiScale)
            Layout.rightMargin: Math.round(4 * root.uiScale)
            spacing: Math.round(6 * root.uiScale)

            Repeater {
                model: Workspaces.sortedMonitors()

                Rectangle {
                    id: monChip
                    required property var modelData
                    readonly property string monName: modelData ? modelData.name : ""
                    readonly property bool pinned: StreamShield.isMonitorExplicitlyPinned(monName)
                    readonly property bool targeted: StreamShield.isMonitorTargeted(monName)

                    implicitHeight: Math.round(26 * root.uiScale)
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

            Rectangle {
                visible: StreamShield.pinnedMonitors.length > 0
                implicitHeight: Math.round(26 * root.uiScale)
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

        // Active shielded windows list
        Repeater {
            model: (Config.streamShield.enabled && root.showShieldDetails) ? StreamShield.shieldedWindows : []

            RowLayout {
                required property var modelData
                Layout.fillWidth: true
                Layout.leftMargin: Math.round(4 * root.uiScale)
                spacing: Math.round(6 * root.uiScale)

                Text {
                    text: "•"
                    color: Theme.accent
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        bold: true
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: modelData.ruleName + " (" + modelData.monitorName + ")"
                    textFormat: Text.PlainText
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
