pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

Singleton {
    id: root

    property bool available: false
    property string currentId: "keyboard-se"
    // Temporarily pause Japanese IME while keyboard-driven overlays (launcher /
    // hjkl audio sliders) are open so commands and hjkl keys always arrive as
    // raw Latin input, then restore Japanese when the overlay closes.
    property bool _pausedForOverlay: false

    readonly property bool _rawIsJapanese: {
        const id = (currentId || "").toLowerCase();
        return id === "mozc"
            || id === "anthy"
            || id === "kkc"
            || id === "skk"
            || id === "keyboard-jp"
            || id.startsWith("mozc")
            || id.endsWith("-jp");
    }

    readonly property bool isJapanese: _pausedForOverlay || _rawIsJapanese
    readonly property bool overlayActive: ShellState.locked
        || ShellState.launcherOpen
        || ShellState.audioOpen
        || ShellState.kiwiOpen
        || ShellState.networkOpen
        || ShellState.yakuSheetOpen
        || (ShellState.notificationsOpen && !ShellState.notificationReplyFocused)

    readonly property string shortLabel: isJapanese ? "あ" : "SE"
    readonly property string fullLabel: isJapanese ? "Japanese (Mozc)" : "Swedish (SE)"

    onOverlayActiveChanged: {
        if (overlayActive) {
            if (_rawIsJapanese && !_pausedForOverlay) {
                _pausedForOverlay = true;
                _runSwitch("-c", "");
            }
        } else if (_pausedForOverlay) {
            _pausedForOverlay = false;
            _runSwitch("-o", "mozc");
        }
    }

    function refresh() {
        if (!pollProc.running)
            pollProc.running = true;
    }

    function _runSwitch(flag, optimisticId) {
        if (switchProc.running)
            switchProc.running = false;
        if (optimisticId)
            currentId = optimisticId;
        switchProc.command = ["fcitx5-remote", flag];
        switchProc.running = true;
    }

    function toggle() {
        if (isJapanese)
            setSwedish();
        else
            setJapanese();
    }

    function setJapanese() {
        _pausedForOverlay = false;
        _runSwitch("-o", "mozc");
    }

    function setSwedish() {
        _pausedForOverlay = false;
        _runSwitch("-c", "keyboard-se");
    }

    Process {
        id: pollProc
        command: ["sh", "-c", "command -v fcitx5-remote >/dev/null 2>&1 && fcitx5-remote -n"]

        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const name = text.trim();
                if (name.length > 0) {
                    root.available = true;
                    root.currentId = name;
                }
            }
        }

        onExited: exitCode => {
            if (exitCode !== 0) {
                root.available = false;
                root.currentId = "keyboard-se";
            }
        }
    }

    Process {
        id: switchProc
        onExited: root.refresh()
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
