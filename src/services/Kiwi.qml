pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

Singleton {
    id: root

    property bool available: false
    property bool enabled: false
    property string preset: "balanced"

    // Highlight dampening pass parameters
    property real ceiling: 0.68
    property real aggressiveness: 0.45
    property real areaSensitivity: 0.50
    property real microContrast: 0.00

    // Independent temporal flashbang guard parameters
    property bool flashEnabled: true
    property real flashStrength: 0.75
    property real flashAttackMs: 40
    property real flashReleaseMs: 1200
    property real toggleFadeMs: 150

    // Live telemetry reported by Kiwi plugin
    property real effectiveMix: 0.0
    property real globalApl: 0.0
    property real peakFlash: 0.0
    property real avgReduction: 0.0

    readonly property int ceilingPercent: Math.round(ceiling * 100)
    readonly property int aggressivenessPercent: Math.round(aggressiveness * 100)
    readonly property int areaSensitivityPercent: Math.round(areaSensitivity * 100)
    readonly property int microContrastPercent: Math.round(microContrast * 100)
    readonly property int flashStrengthPercent: Math.round(flashStrength * 100)
    readonly property int flashReleaseIntMs: Math.round(flashReleaseMs)

    readonly property string presetLabel: {
        if (preset === "gaming")
            return "Gaming";
        if (preset === "balanced")
            return "Balanced";
        if (preset === "heavy")
            return "Heavy";
        return "Custom";
    }

    // Fired on user-initiated changes so KiwiOsd can display feedback.
    signal osdTriggered(string reason)

    property var _pendingQueue: []

    function _enqueueCmd(subcmd, arg) {
        const cmd = ["hyprctl", "kiwi", subcmd];
        if (arg !== undefined && arg !== null && String(arg).length > 0) {
            const parts = String(arg).split(" ");
            for (let i = 0; i < parts.length; i++) {
                if (parts[i].length > 0)
                    cmd.push(parts[i]);
            }
        }
        _pendingQueue.push(cmd);
        _drainQueue();
    }

    function _drainQueue() {
        if (dispatchProc.running || _pendingQueue.length === 0)
            return;
        dispatchProc.command = _pendingQueue.shift();
        dispatchProc.running = true;
    }

    function refresh() {
        if (!statusProc.running)
            statusProc.running = true;
    }

    function toggle(showOsd) {
        enabled = !enabled;
        _enqueueCmd("toggle", enabled ? "on" : "off");
        if (showOsd !== false)
            osdTriggered("toggle");
    }

    function setEnabled(next, showOsd) {
        enabled = !!next;
        _enqueueCmd("toggle", enabled ? "on" : "off");
        if (showOsd !== false)
            osdTriggered("toggle");
    }

    function setPreset(name, showOsd) {
        const p = String(name || "balanced").toLowerCase();
        preset = p;
        if (p === "gaming") {
            ceiling = 0.80;
            aggressiveness = 0.25;
            areaSensitivity = 0.60;
            microContrast = 0.00;
            flashEnabled = true;
            flashStrength = 0.85;
            flashAttackMs = 30;
            flashReleaseMs = 1100;
        } else if (p === "balanced") {
            ceiling = 0.68;
            aggressiveness = 0.45;
            areaSensitivity = 0.50;
            microContrast = 0.00;
            flashEnabled = true;
            flashStrength = 0.75;
            flashAttackMs = 40;
            flashReleaseMs = 1200;
        } else if (p === "heavy") {
            ceiling = 0.52;
            aggressiveness = 0.70;
            areaSensitivity = 0.40;
            microContrast = 0.00;
            flashEnabled = true;
            flashStrength = 0.85;
            flashAttackMs = 35;
            flashReleaseMs = 1500;
        }
        _enqueueCmd("preset", p);
        if (showOsd !== false)
            osdTriggered("preset");
    }

    function cyclePreset(delta, showOsd) {
        const order = ["gaming", "balanced", "heavy"];
        const idx = order.indexOf(preset);
        const step = (delta === undefined || delta === null) ? 1 : delta;
        const nextIdx = idx < 0 ? 1 : ((idx + step) % order.length + order.length) % order.length;
        setPreset(order[nextIdx], showOsd);
    }

    function setCeiling(val, showOsd) {
        const clamped = Math.max(0.20, Math.min(1.00, Number(val)));
        ceiling = clamped;
        preset = "custom";
        _enqueueCmd("set", "ceiling " + clamped.toFixed(3));
        if (showOsd !== false)
            osdTriggered("ceiling");
    }

    function adjustCeiling(delta, showOsd) {
        setCeiling(ceiling + Number(delta), showOsd);
    }

    function setAggressiveness(val) {
        const clamped = Math.max(0.0, Math.min(1.0, Number(val)));
        aggressiveness = clamped;
        preset = "custom";
        _enqueueCmd("set", "aggressiveness " + clamped.toFixed(3));
    }

    function setAreaSensitivity(val) {
        const clamped = Math.max(0.0, Math.min(1.0, Number(val)));
        areaSensitivity = clamped;
        preset = "custom";
        _enqueueCmd("set", "area_sensitivity " + clamped.toFixed(3));
    }

    function setMicroContrast(val) {
        const clamped = Math.max(0.0, Math.min(1.0, Number(val)));
        microContrast = clamped;
        preset = "custom";
        _enqueueCmd("set", "micro_contrast " + clamped.toFixed(3));
    }

    function toggleFlash(showOsd) {
        flashEnabled = !flashEnabled;
        _enqueueCmd("flash", flashEnabled ? "on" : "off");
        if (showOsd !== false)
            osdTriggered("flash");
    }

    function setFlashStrength(val) {
        const clamped = Math.max(0.0, Math.min(1.0, Number(val)));
        flashStrength = clamped;
        preset = "custom";
        _enqueueCmd("set", "flash_strength " + clamped.toFixed(3));
    }

    function setFlashReleaseMs(val) {
        const clamped = Math.max(200, Math.min(4000, Math.round(Number(val))));
        flashReleaseMs = clamped;
        preset = "custom";
        _enqueueCmd("set", "flash_release_ms " + clamped);
    }

    function resetPreset(showOsd) {
        const target = (preset === "gaming" || preset === "balanced" || preset === "heavy") ? preset : "balanced";
        setPreset(target, showOsd);
    }

    function statusJson() {
        return JSON.stringify({
            available: available,
            enabled: enabled,
            preset: preset,
            ceiling: ceiling,
            aggressiveness: aggressiveness,
            areaSensitivity: areaSensitivity,
            microContrast: microContrast,
            flashEnabled: flashEnabled,
            flashStrength: flashStrength,
            flashAttackMs: flashAttackMs,
            flashReleaseMs: flashReleaseMs,
            globalApl: globalApl,
            peakFlash: peakFlash,
            avgReduction: avgReduction
        });
    }

    Process {
        id: statusProc
        command: ["hyprctl", "-j", "kiwi"]

        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const raw = text.trim();
                if (!raw || raw[0] !== "{") {
                    root.available = false;
                    return;
                }
                try {
                    const d = JSON.parse(raw);
                    root.available = true;
                    // Avoid clobbering optimistic state while a dispatch is in flight
                    if (root._pendingQueue.length === 0 && !dispatchProc.running) {
                        if (typeof d.enabled === "boolean")
                            root.enabled = d.enabled;
                        if (typeof d.preset === "string")
                            root.preset = d.preset;
                        if (typeof d.ceiling === "number")
                            root.ceiling = d.ceiling;
                        if (typeof d.aggressiveness === "number")
                            root.aggressiveness = d.aggressiveness;
                        if (typeof d.areaSensitivity === "number")
                            root.areaSensitivity = d.areaSensitivity;
                        if (typeof d.microContrast === "number")
                            root.microContrast = d.microContrast;
                        if (typeof d.flashEnabled === "boolean")
                            root.flashEnabled = d.flashEnabled;
                        if (typeof d.flashStrength === "number")
                            root.flashStrength = d.flashStrength;
                        if (typeof d.flashAttackMs === "number")
                            root.flashAttackMs = d.flashAttackMs;
                        if (typeof d.flashReleaseMs === "number")
                            root.flashReleaseMs = d.flashReleaseMs;
                        if (typeof d.toggleFadeMs === "number")
                            root.toggleFadeMs = d.toggleFadeMs;
                    }
                    if (typeof d.effectiveMix === "number")
                        root.effectiveMix = d.effectiveMix;
                    if (typeof d.globalApl === "number")
                        root.globalApl = d.globalApl;
                    if (typeof d.peakFlash === "number")
                        root.peakFlash = d.peakFlash;
                    if (typeof d.avgReduction === "number")
                        root.avgReduction = d.avgReduction;
                } catch (e) {
                    root.available = false;
                }
            }
        }

        onExited: exitCode => {
            if (exitCode !== 0)
                root.available = false;
        }
    }

    Process {
        id: dispatchProc
        onExited: {
            if (root._pendingQueue.length > 0)
                root._drainQueue();
            else
                root.refresh();
        }
    }

    Timer {
        id: pollTimer
        interval: ShellState.kiwiOpen
            ? Math.max(150, Config.kiwi.overlayPollIntervalMs)
            : Math.max(250, Config.kiwi.pollIntervalMs)
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
