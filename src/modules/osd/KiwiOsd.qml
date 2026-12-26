import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

PanelWindow {
    id: root

    property bool shown: false
    property string lastReason: "ceiling"

    readonly property ShellScreen targetScreen: ShellState.pickPreferredScreen(Config.bar.preferredMonitors)

    readonly property string monitorName: targetScreen ? targetScreen.name : ""
    readonly property real uiScale: Theme.scaleForScreen(targetScreen, monitorName)

    // Normalize 0.20..1.00 ceiling into 0..1 bar fill
    readonly property real fillRatio: Math.max(0, Math.min(1, (Kiwi.ceiling - 0.20) / 0.80))

    readonly property color accentColor: {
        if (!Kiwi.enabled)
            return Theme.muted;
        if (lastReason === "flash")
            return Kiwi.flashEnabled ? Theme.yellow : Theme.muted;
        if (Kiwi.preset === "heavy")
            return Theme.accent;
        if (Kiwi.preset === "gaming")
            return Theme.blue;
        return Theme.green;
    }

    readonly property string topLabel: {
        if (!Kiwi.enabled)
            return "OFF";
        if (lastReason === "flash")
            return Kiwi.flashEnabled ? "FL+" : "FL-";
        return String(Kiwi.ceilingPercent);
    }

    readonly property string iconGlyph: {
        if (lastReason === "flash")
            return Kiwi.flashEnabled ? "󱐋" : "󱐌";
        return Kiwi.enabled ? "󰃟" : "󰃞";
    }

    visible: targetScreen !== null && (shown || card.opacity > 0.01) && !ShellState.kiwiOpen && !ShellState.locked
    screen: targetScreen

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "bowerbird-kiwi-osd"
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
        interval: Math.max(400, Config.kiwi.osdHideMs)
        repeat: false
        onTriggered: {
            root.shown = false;
            if (ShellState.activeVerticalOsd === "kiwi")
                ShellState.activeVerticalOsd = "";
        }
    }

    Connections {
        target: Kiwi
        function onOsdTriggered(reason) {
            if (ShellState.kiwiOpen || ShellState.locked)
                return;
            ShellState.activeVerticalOsd = "kiwi";
            root.lastReason = reason || "ceiling";
            root.shown = true;
            hideTimer.restart();
        }
    }

    Connections {
        target: ShellState
        function onKiwiOpenChanged() {
            if (ShellState.kiwiOpen) {
                hideTimer.stop();
                root.shown = false;
            }
        }
        function onActiveVerticalOsdChanged() {
            if (ShellState.activeVerticalOsd !== "kiwi" && root.shown) {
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
        labelText: root.topLabel
        labelColor: Kiwi.enabled ? Theme.fg : Theme.muted
        iconGlyph: root.iconGlyph
        accentColor: root.accentColor
        cardBorderColor: Kiwi.enabled ? root.accentColor : Theme.muted
        fillRatio: Kiwi.enabled ? root.fillRatio : 0
    }
}
