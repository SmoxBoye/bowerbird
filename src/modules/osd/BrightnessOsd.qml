import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

PanelWindow {
    id: root

    property bool shown: false

    readonly property ShellScreen targetScreen: ShellState.pickPreferredScreen(Config.bar.preferredMonitors)

    readonly property string monitorName: targetScreen ? targetScreen.name : ""
    readonly property real uiScale: Theme.scaleForScreen(targetScreen, monitorName)

    visible: Brightness.available
        && targetScreen !== null
        && (shown || card.opacity > 0.01)
        && !ShellState.powerPopupOpen
        && !ShellState.locked
    screen: targetScreen

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "bowerbird-brightness-osd"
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
            if (ShellState.activeVerticalOsd === "brightness")
                ShellState.activeVerticalOsd = "";
        }
    }

    Connections {
        target: Brightness
        function onOsdTriggered() {
            if (ShellState.powerPopupOpen || ShellState.locked)
                return;
            ShellState.activeVerticalOsd = "brightness";
            root.shown = true;
            hideTimer.restart();
        }
    }

    Connections {
        target: ShellState
        function onPowerPopupOpenChanged() {
            if (ShellState.powerPopupOpen) {
                hideTimer.stop();
                root.shown = false;
            }
        }
        function onActiveVerticalOsdChanged() {
            if (ShellState.activeVerticalOsd !== "brightness" && root.shown) {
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
        labelText: String(Brightness.percent)
        labelColor: Theme.fg
        iconGlyph: Brightness.iconGlyph
        accentColor: Theme.yellow
        cardBorderColor: Theme.muted
        fillRatio: Brightness.ratio
    }
}
