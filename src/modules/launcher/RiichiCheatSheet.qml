import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.services

Scope {
    id: scopeRoot

    readonly property string windowTitle: "Bowerbird — Riichi Yaku Cheat Sheet"
    property bool _floatRuleInstalled: false

    // Ensure the popped-out FloatingWindow opens floating & centered by default on Hyprland
    function ensureFloatingWindowRule() {
        if (_floatRuleInstalled)
            return;
        _floatRuleInstalled = true;
        if (Workspaces.useLua) {
            ruleProc.command = [
                "hyprctl", "repl",
                'if not _G.__bowerbird_yaku_float_rule then '
                + '_G.__bowerbird_yaku_float_rule = hl.window_rule({ '
                + 'name = "bowerbird-yaku-sheet-float", '
                + 'match = { title = "^' + windowTitle + '$" }, '
                + 'float = true, center = true '
                + '}) end'
            ];
            ruleProc.running = true;
        } else {
            Hyprland.dispatch("keyword windowrulev2 float, title:^(" + windowTitle + ")$");
            Hyprland.dispatch("keyword windowrulev2 center, title:^(" + windowTitle + ")$");
        }
    }

    Process {
        id: ruleProc
    }

    Connections {
        target: Workspaces
        function onUseLuaChanged() {
            if (Workspaces.useLua) {
                scopeRoot._floatRuleInstalled = false;
                scopeRoot.ensureFloatingWindowRule();
            }
        }
    }

    Connections {
        target: ShellState
        function onYakuSheetPoppedOutChanged() {
            if (ShellState.yakuSheetPoppedOut)
                scopeRoot.ensureFloatingWindowRule();
        }
    }

    Component.onCompleted: {
        // Pre-register the floating rule early so even the very first Pop Out floats on frame 0
        Qt.callLater(() => scopeRoot.ensureFloatingWindowRule());
    }

    // --- Mode 1: Quick Overlay (closes on click outside or Esc, press `p` to Pop Out) ---
    PanelWindow {
        id: overlayWin

        property ShellScreen activeScreen: ShellState.pickFocusedScreen()
        property bool shown: false
        property bool grabbingFocus: false

        readonly property string monitorName: activeScreen ? activeScreen.name : ""
        readonly property real uiScale: Theme.scaleForScreen(activeScreen, monitorName)

        function open() {
            activeScreen = ShellState.pickFocusedScreen();
            overlayContent.resetScroll();
            grabbingFocus = true;
            shown = true;
            releaseFocusGrabTimer.restart();
            overlayContent.focusKeyboard();
            Qt.callLater(() => overlayContent.focusKeyboard());
        }

        function close() {
            releaseFocusGrabTimer.stop();
            grabbingFocus = false;
            ShellState.yakuSheetOpen = false;
        }

        Timer {
            id: releaseFocusGrabTimer
            interval: 60
            repeat: false
            onTriggered: overlayWin.grabbingFocus = false
        }

        visible: shown && activeScreen !== null
        screen: activeScreen
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: !shown
            ? WlrKeyboardFocus.None
            : (grabbingFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)
        WlrLayershell.namespace: "bowerbird-yaku-sheet"
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        Connections {
            target: Quickshell
            function onScreensChanged() {
                if (overlayWin.shown) {
                    overlayWin.activeScreen = ShellState.pickFocusedScreen();
                    if (!overlayWin.activeScreen)
                        overlayWin.close();
                }
            }
        }

        Connections {
            target: ShellState
            function onYakuSheetOpenChanged() {
                if (ShellState.yakuSheetOpen)
                    overlayWin.open();
                else {
                    releaseFocusGrabTimer.stop();
                    overlayWin.grabbingFocus = false;
                    overlayWin.shown = false;
                }
            }
        }

        Component.onCompleted: {
            if (ShellState.yakuSheetOpen)
                open();
        }

        Rectangle {
            anchors.fill: parent
            color: "#800f1018"

            MouseArea {
                anchors.fill: parent
                onClicked: overlayWin.close()
            }
        }

        RiichiCheatSheetContent {
            id: overlayContent
            anchors.centerIn: parent
            width: Math.min(parent.width - Math.round(48 * overlayWin.uiScale), Math.round(1680 * overlayWin.uiScale))
            height: Math.min(parent.height - Math.round(72 * overlayWin.uiScale), Math.round(parent.height * 0.90))
            uiScale: overlayWin.uiScale
            isPoppedOut: false

            onCloseRequested: overlayWin.close()
            onPopOutToggled: ShellState.popOutYakuSheet()
        }
    }

    // --- Mode 2: Popped-out Real Floating Window (stays open across monitors/overlays) ---
    LazyLoader {
        active: ShellState.yakuSheetPoppedOut

        FloatingWindow {
            id: floatingWin

            readonly property string monitorName: screen ? screen.name : ""
            readonly property real uiScale: Theme.scaleForScreen(screen, monitorName)

            title: scopeRoot.windowTitle
            implicitWidth: Math.round(1480 * uiScale)
            implicitHeight: Math.round(860 * uiScale)
            minimumSize: Qt.size(Math.round(540 * uiScale), Math.round(420 * uiScale))
            color: Theme.bg
            visible: true

            // Sync back to ShellState if closed via Hyprland (e.g. Super+Q)
            onVisibleChanged: {
                if (!visible && ShellState.yakuSheetPoppedOut)
                    ShellState.closeYakuSheetWindow();
            }

            RiichiCheatSheetContent {
                anchors.fill: parent
                uiScale: floatingWin.uiScale
                isPoppedOut: true

                onCloseRequested: ShellState.closeYakuSheetWindow()
                onPopOutToggled: ShellState.dockYakuSheet()
            }
        }
    }
}
