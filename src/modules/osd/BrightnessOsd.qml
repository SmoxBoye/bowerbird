import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

PanelWindow {
    id: root

    property bool shown: false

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
        onTriggered: root.shown = false
    }

    Connections {
        target: Brightness
        function onOsdTriggered() {
            if (ShellState.powerPopupOpen || ShellState.locked)
                return;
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
