pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

Singleton {
    id: root

    property real cpuUsage: 0
    property int memUsage: 0
    property int cpuTemp: -1
    property real _lastCpuIdle: 0
    property real _lastCpuTotal: 0
    property string _detectedTempPath: ""

    readonly property string tempPath: Config.stats.cpuTempPath || _detectedTempPath

    // Discover CPU package temperature sensor once at startup (handles shifting hwmon indices).
    Process {
        id: tempDiscoverProc
        command: [
            "sh", "-c",
            "for drv in coretemp k10temp zenpower cpu_thermal; do "
            + "for d in /sys/class/hwmon/hwmon*; do "
            + "[ \"$(cat \"$d/name\" 2>/dev/null)\" = \"$drv\" ] || continue; "
            + "for t in \"$d\"/temp*_input; do "
            + "[ -f \"$t\" ] || continue; "
            + "lbl=$(cat \"${t%_input}_label\" 2>/dev/null || true); "
            + "case \"$lbl\" in *Package*|Tctl|Tdie) echo \"$t\"; exit 0 ;; esac; "
            + "done; "
            + "[ -f \"$d/temp1_input\" ] && { echo \"$d/temp1_input\"; exit 0; }; "
            + "done; done; "
            + "[ -f /sys/class/thermal/thermal_zone0/temp ] && echo /sys/class/thermal/thermal_zone0/temp"
        ]
        running: Config.stats.showCpuTemp && Config.stats.cpuTempPath === ""
        stdout: SplitParser {
            onRead: data => {
                const p = data ? data.trim() : "";
                if (p) {
                    root._detectedTempPath = p;
                    tempFile.reload();
                }
            }
        }
    }

    FileView {
        id: statFile
        path: "/proc/stat"
        blockLoading: false
        watchChanges: false
        printErrors: false

        onLoaded: {
            const content = text();
            if (!content)
                return;
            const firstLine = content.split("\n")[0];
            if (!firstLine)
                return;

            const parts = firstLine.trim().split(/\s+/);
            if (parts[0] !== "cpu" || parts.length < 5)
                return;

            let total = 0;
            const limit = Math.min(parts.length, 9); // user, nice, system, idle, iowait, irq, softirq, steal
            for (let i = 1; i < limit; i++)
                total += parseInt(parts[i], 10) || 0;

            const idle = (parseInt(parts[4], 10) || 0) + (parseInt(parts[5], 10) || 0);

            if (root._lastCpuTotal > 0) {
                const diffTotal = total - root._lastCpuTotal;
                const diffIdle = idle - root._lastCpuIdle;
                if (diffTotal > 0) {
                    const rawUsage = Math.max(0, Math.min(100, 100 * (1 - (diffIdle / diffTotal))));
                    const alpha = Math.max(0.05, Math.min(1.0, Config.stats.cpuSmoothing));
                    root.cpuUsage = (rawUsage * alpha) + (root.cpuUsage * (1 - alpha));
                }
            }

            root._lastCpuTotal = total;
            root._lastCpuIdle = idle;
        }
    }

    FileView {
        id: memFile
        path: "/proc/meminfo"
        blockLoading: false
        watchChanges: false
        printErrors: false

        onLoaded: {
            const content = text();
            if (!content)
                return;

            const totalMatch = content.match(/^MemTotal:\s+(\d+)/m);
            const availMatch = content.match(/^MemAvailable:\s+(\d+)/m) || content.match(/^MemFree:\s+(\d+)/m);
            if (!totalMatch || !availMatch)
                return;

            const total = parseInt(totalMatch[1], 10);
            const available = parseInt(availMatch[1], 10);
            if (total > 0)
                root.memUsage = Math.max(0, Math.min(100, Math.round(100 * (total - available) / total)));
        }
    }

    FileView {
        id: tempFile
        path: root.tempPath
        blockLoading: false
        watchChanges: false
        printErrors: false

        onLoaded: {
            const raw = parseInt((text() || "").trim(), 10);
            if (!isNaN(raw))
                root.cpuTemp = raw > 1000 ? Math.round(raw / 1000) : raw;
        }
    }

    Timer {
        interval: Math.max(250, Config.stats.pollIntervalMs)
        running: !ShellState.locked && (Config.stats.showCpu || Config.stats.showMem || Config.stats.showCpuTemp)
        repeat: true
        triggeredOnStart: true

        onTriggered: {
            if (Config.stats.showCpu)
                statFile.reload();
            if (Config.stats.showMem)
                memFile.reload();
            if (Config.stats.showCpuTemp && root.tempPath !== "")
                tempFile.reload();
        }
    }
}
