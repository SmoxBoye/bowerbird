pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

Singleton {
    id: root

    property bool available: false
    property bool _checkedBinary: false
    property bool _binaryPresent: true
    property string _queuedSwitchFlag: ""
    property string currentId: "keyboard-se"
    // Temporarily pause Japanese IME while keyboard-driven overlays (launcher /
    // hjkl audio sliders) are open so commands and hjkl keys always arrive as
    // raw Latin input, then restore Japanese when the overlay closes.
    property bool _pausedForOverlay: false

    readonly property bool rawIsJapanese: {
        const id = (currentId || "").toLowerCase();
        return id === "mozc"
            || id === "anthy"
            || id === "kkc"
            || id === "skk"
            || id === "keyboard-jp"
            || id.startsWith("mozc")
            || id.endsWith("-jp");
    }

    readonly property bool isJapanese: _pausedForOverlay || rawIsJapanese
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
            if (rawIsJapanese && !_pausedForOverlay) {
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
        if (!_binaryPresent)
            return;
        if (optimisticId)
            currentId = optimisticId;
        if (switchProc.running) {
            _queuedSwitchFlag = flag;
            return;
        }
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
        command: ["sh", "-c", "command -v fcitx5-remote >/dev/null 2>&1 || exit 127; fcitx5-remote -n"]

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
            root._checkedBinary = true;
            if (exitCode === 127) {
                root._binaryPresent = false;
                root.available = false;
                root.currentId = "keyboard-se";
            } else if (exitCode !== 0) {
                root._binaryPresent = true;
                root.available = false;
                root.currentId = "keyboard-se";
            } else {
                root._binaryPresent = true;
            }
        }
    }

    Process {
        id: switchProc
        onExited: {
            if (root._queuedSwitchFlag.length > 0) {
                const nextFlag = root._queuedSwitchFlag;
                root._queuedSwitchFlag = "";
                switchProc.command = ["fcitx5-remote", nextFlag];
                switchProc.running = true;
            } else {
                root.refresh();
            }
        }
    }

    Timer {
        interval: 1000
        running: root._binaryPresent && !ShellState.locked && (Config.bar.showInputMethod || Config.modules.lock || !root._checkedBinary)
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
