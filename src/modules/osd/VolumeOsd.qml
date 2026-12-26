import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

PanelWindow {
    id: root

    property bool shown: false
    property string activeKind: "sink"

    readonly property ShellScreen targetScreen: ShellState.pickPreferredScreen(Config.bar.preferredMonitors)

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

    visible: targetScreen !== null && (shown || card.opacity > 0.01) && !ShellState.audioOpen && !ShellState.locked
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
        onTriggered: {
            root.shown = false;
            if (ShellState.activeVerticalOsd === "volume")
                ShellState.activeVerticalOsd = "";
        }
    }

    Connections {
        target: Audio
        function onOsdTriggered(kind) {
            if (ShellState.audioOpen || ShellState.locked)
                return;
            ShellState.activeVerticalOsd = "volume";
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
        function onActiveVerticalOsdChanged() {
            if (ShellState.activeVerticalOsd !== "volume" && root.shown) {
                hideTimer.stop();
                root.shown = false;
            }
        }
        function onLockedChanged() {
            if (ShellState.locked) {
                hideTimer.stop();
                root.shown = false;
            }
        }
    }

    VerticalOsdCard {
        id: card
        uiScale: root.uiScale
        shown: root.shown
        labelText: root.currentMuted ? "—" : String(root.currentPercent)
        labelColor: root.currentMuted ? Theme.red : Theme.fg
        iconGlyph: root.iconGlyph
        accentColor: root.accentColor
        cardBorderColor: root.currentMuted ? Theme.red : Theme.muted
        fillRatio: root.currentMuted ? 0 : root.fillRatio
    }
}
