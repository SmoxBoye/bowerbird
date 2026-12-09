import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

PanelWindow {
    id: root

    property bool shown: false
    property string activeKind: "sink"

    readonly property ShellScreen targetScreen: {
        const screens = Quickshell.screens;
        const prefs = Config.bar.preferredMonitors;
        for (let p = 0; p < prefs.length; p++) {
            for (let s = 0; s < screens.length; s++) {
                if (screens[s] && screens[s].name === prefs[p])
                    return screens[s];
            }
        }
        return screens.length > 0 ? screens[0] : null;
    }

    readonly property string monitorName: targetScreen ? targetScreen.name : ""
    readonly property real uiScale: Theme.scaleForScreen(targetScreen, monitorName)

    readonly property bool isSource: activeKind === "source"
    readonly property int currentPercent: isSource ? Audio.sourcePercent : Audio.sinkPercent
    readonly property bool currentMuted: isSource ? Audio.sourceMuted : Audio.sinkMuted
    readonly property real fillRatio: Math.max(0, Math.min(1, (isSource ? Audio.sourceVolume : Audio.sinkVolume) / Audio.maxVol))

    readonly property color accentColor: {
        if (currentMuted)
            return Theme.red;
        if (currentPercent > 100)
            return Theme.yellow;
        return isSource ? Theme.blue : Theme.accent;
    }

    readonly property string iconGlyph: {
        if (isSource)
            return currentMuted ? "󰍭" : "󰍬";
        if (currentMuted || currentPercent === 0)
            return "󰖁";
        if (currentPercent < 35)
            return "󰕿";
        if (currentPercent < 70)
            return "󰖀";
        return "󰕾";
    }

    visible: targetScreen !== null && (shown || card.opacity > 0.01) && !ShellState.audioOpen
    screen: targetScreen

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "bowerbird-volume-osd"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    color: "transparent"

    anchors {
        top: true
        right: true
    }

    margins {
        top: Math.round(18 * uiScale)
        right: Math.round(18 * uiScale)
    }

    implicitWidth: Math.round(52 * uiScale)
    implicitHeight: Math.round(212 * uiScale)

    Timer {
        id: hideTimer
        interval: Math.max(400, Config.audio.osdHideMs)
        repeat: false
        onTriggered: root.shown = false
    }

    Connections {
        target: Audio
        function onOsdTriggered(kind) {
            if (ShellState.audioOpen)
                return;
            root.activeKind = kind;
            root.shown = true;
            hideTimer.restart();
        }
    }

    Connections {
        target: ShellState
        function onAudioOpenChanged() {
            if (ShellState.audioOpen) {
                hideTimer.stop();
                root.shown = false;
            }
        }
    }

    Rectangle {
        id: card
        anchors.fill: parent
        radius: Math.round((Theme.radius + 6) * root.uiScale)
        color: Theme.bg
        border.width: 1
        border.color: root.currentMuted ? Theme.red : Theme.muted
        opacity: root.shown ? 0.96 : 0.0

        Behavior on opacity {
            NumberAnimation {
                duration: root.shown ? 100 : 220
                easing.type: Easing.OutCubic
            }
        }

        ColumnLayout {
            anchors {
                fill: parent
                topMargin: Math.round(12 * root.uiScale)
                bottomMargin: Math.round(12 * root.uiScale)
                leftMargin: Math.round(8 * root.uiScale)
                rightMargin: Math.round(8 * root.uiScale)
            }
            spacing: Math.round(10 * root.uiScale)

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.currentMuted ? "—" : String(root.currentPercent)
                color: root.currentMuted ? Theme.red : Theme.fg
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                    bold: true
                }
            }

            // Vertical fill bar
            Rectangle {
                id: track
                Layout.alignment: Qt.AlignHCenter
                Layout.fillHeight: true
                implicitWidth: Math.round(8 * root.uiScale)
                radius: Math.round(4 * root.uiScale)
                color: Theme.surface
                clip: true

                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }
                    height: Math.round(parent.height * (root.currentMuted ? 0 : root.fillRatio))
                    radius: parent.radius
                    color: root.accentColor

                    Behavior on height {
                        NumberAnimation {
                            duration: 85
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.iconGlyph
                color: root.accentColor
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round((Theme.fontSize + 4) * root.uiScale)
                }
            }
        }
    }
}
