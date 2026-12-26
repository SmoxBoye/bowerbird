pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    signal osdTriggered()

    property bool available: false
    property string devicePath: ""
    property string deviceName: ""
    property int currentRaw: 0
    property int maxRaw: 100
    property bool _initialized: false
    property int _pendingSetPercent: -1

    readonly property real ratio: maxRaw > 0 ? Math.max(0, Math.min(1, currentRaw / maxRaw)) : 0
    readonly property int percent: Math.round(ratio * 100)

    readonly property string iconGlyph: {
        if (percent <= 25) return "󰃞";
        if (percent <= 65) return "󰃟";
        return "󰃠";
    }

    function setPercent(pct) {
        if (!available)
            return;
        const clamped = Math.max(1, Math.min(100, Math.round(pct)));
        // Optimistic update for responsive slider dragging
        if (maxRaw > 0)
            currentRaw = Math.max(1, Math.round((clamped / 100) * maxRaw));

        if (setProc.running) {
            _pendingSetPercent = clamped;
            return;
        }
        _runSet(clamped);
    }

    function setRatio(r) {
        setPercent(Math.round(Math.max(0.01, Math.min(1, r)) * 100));
    }

    function adjust(deltaPercent) {
        if (!available)
            return;
        setPercent(percent + deltaPercent);
    }

    function _runSet(pct) {
        setProc.command = deviceName
            ? ["brightnessctl", "-q", "-d", deviceName, "set", pct + "%"]
            : ["brightnessctl", "-q", "set", pct + "%"];
        setProc.running = true;
    }

    // Discover backlight device once on startup (and verify brightnessctl is available)
    Process {
        id: detectProc
        command: [
            "sh", "-c",
            "command -v brightnessctl >/dev/null 2>&1 || exit 1; "
            + "for d in /sys/class/backlight/intel_backlight /sys/class/backlight/amdgpu_bl* /sys/class/backlight/*; do "
            + "if [ -r \"$d/brightness\" ] && [ -r \"$d/max_brightness\" ]; then "
            + "printf '%s\\n%s\\n%s\\n' \"$d\" \"$(cat \"$d/max_brightness\")\" \"$(cat \"$d/brightness\")\"; exit 0; fi; done; exit 1"
        ]
        running: true

        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const lines = text.trim().split("\n");
                if (lines.length >= 3) {
                    const dev = lines[0].trim();
                    const mx = parseInt(lines[1].trim(), 10);
                    const cur = parseInt(lines[2].trim(), 10);
                    if (dev.length > 0 && !isNaN(mx) && mx > 0 && !isNaN(cur)) {
                        const parts = dev.split("/");
                        root.devicePath = dev;
                        root.deviceName = parts[parts.length - 1] || "";
                        root.maxRaw = mx;
                        root.currentRaw = cur;
                        root.available = true;
                        Qt.callLater(() => { root._initialized = true; });
                        return;
                    }
                }
                root.available = false;
            }
        }
    }

    // Watch sysfs brightness file directly for external changes (e.g. hardware brightness keys)
    FileView {
        id: brightnessFile
        path: root.devicePath ? (root.devicePath + "/brightness") : ""
        watchChanges: root.available
        printErrors: false

        onFileChanged: reload()
        onLoaded: {
            const val = parseInt(text().trim(), 10);
            if (!isNaN(val) && val !== root.currentRaw) {
                root.currentRaw = val;
                if (root._initialized)
                    root.osdTriggered();
            }
        }
    }

    // Light fallback poll for sysfs drivers that don't emit inotify events; paused while locked
    Timer {
        interval: 800
        running: root.available && !ShellState.locked
        repeat: true
        onTriggered: {
            if (brightnessFile.path)
                brightnessFile.reload();
        }
    }

    Process {
        id: setProc
        onExited: {
            if (root._pendingSetPercent >= 0) {
                const next = root._pendingSetPercent;
                root._pendingSetPercent = -1;
                root._runSet(next);
            } else if (brightnessFile.path) {
                brightnessFile.reload();
            }
        }
    }
}
