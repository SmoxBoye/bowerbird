pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.config

Singleton {
    id: root

    // --- Mouse (UPower) ---
    readonly property UPowerDevice mouseDevice: {
        const filter = (Config.stats.mouseModelFilter || "").toLowerCase();
        const devices = UPower.devices.values;
        let fallback = null;

        for (let i = 0; i < devices.length; i++) {
            const dev = devices[i];
            if (!dev || dev.type !== UPowerDeviceType.Mouse || !dev.isPresent)
                continue;
            if (filter.length === 0)
                return dev;
            if ((dev.model || "").toLowerCase().includes(filter))
                return dev;
            if (!fallback)
                fallback = dev;
        }
        return fallback;
    }

    readonly property bool hasMouse: mouseDevice !== null && mouseDevice.ready
    readonly property string mouseName: (mouseDevice && mouseDevice.model) ? mouseDevice.model : "Mouse"
    readonly property int mousePercent: {
        if (!hasMouse)
            return -1;
        const raw = mouseDevice.percentage;
        const scaled = raw <= 1.0 ? raw * 100 : raw;
        return Math.max(0, Math.min(100, Math.round(scaled)));
    }
    readonly property bool mouseCharging: hasMouse && mouseDevice.state === UPowerDeviceState.Charging
    readonly property bool mouseLow: hasMouse && !mouseCharging && mousePercent >= 0 && mousePercent <= Config.stats.batteryLowThreshold
    readonly property bool mouseCritical: hasMouse && !mouseCharging && mousePercent >= 0 && mousePercent <= Config.stats.batteryCriticalThreshold
    readonly property bool mouseFinal: hasMouse && !mouseCharging && mousePercent >= 0 && mousePercent <= Config.stats.batteryFinalThreshold
    readonly property string mouseLabel: {
        if (!hasMouse)
            return "Offline";
        return (mouseCharging ? "󰂄 " : "") + mousePercent + "%";
    }

    // --- Headset (UPower first, HeadsetControl fallback for vendor-HID headsets like ASTRO A50) ---
    readonly property UPowerDevice upowerHeadset: {
        const devices = UPower.devices.values;
        for (let i = 0; i < devices.length; i++) {
            const dev = devices[i];
            if (!dev || !dev.isPresent)
                continue;
            if (dev.type === UPowerDeviceType.Headset || dev.type === UPowerDeviceType.Headphones)
                return dev;
        }
        return null;
    }

    property bool _hcAvailable: false
    property int _hcPercent: -1
    property bool _hcCharging: false
    property string _hcName: "Headset"

    readonly property bool _hasUpowerHeadset: upowerHeadset !== null && upowerHeadset.ready
    readonly property bool hasHeadset: _hasUpowerHeadset || _hcAvailable
    readonly property string headsetName: _hasUpowerHeadset
        ? (upowerHeadset.model || "Headset")
        : (_hcName || "Headset")
    readonly property int headsetPercent: {
        if (_hasUpowerHeadset) {
            const raw = upowerHeadset.percentage;
            const scaled = raw <= 1.0 ? raw * 100 : raw;
            return Math.max(0, Math.min(100, Math.round(scaled)));
        }
        return _hcAvailable ? _hcPercent : -1;
    }
    readonly property bool headsetCharging: _hasUpowerHeadset
        ? upowerHeadset.state === UPowerDeviceState.Charging
        : (_hcAvailable && _hcCharging)
    readonly property bool headsetLow: hasHeadset && !headsetCharging && headsetPercent >= 0 && headsetPercent <= Config.stats.batteryLowThreshold
    readonly property bool headsetCritical: hasHeadset && !headsetCharging && headsetPercent >= 0 && headsetPercent <= Config.stats.batteryCriticalThreshold
    readonly property bool headsetFinal: hasHeadset && !headsetCharging && headsetPercent >= 0 && headsetPercent <= Config.stats.batteryFinalThreshold
    readonly property string headsetLabel: {
        if (!hasHeadset)
            return "Offline";
        if (headsetPercent < 0)
            return headsetCharging ? "󰂄 Charging" : "Offline";
        return (headsetCharging ? "󰂄 " : "") + headsetPercent + "%";
    }

    // --- Low / Critical / Final Battery Toast Alerts ---
    // Alert level already fired per device: 0 = none, 1 = low, 2 = critical, 3 = final (1%)
    property int _mouseNotifiedTier: 0
    property int _headsetNotifiedTier: 0
    property var _alertQueue: []
    property var activeAlert: null
    readonly property bool alertVisible: activeAlert !== null

    readonly property var _mouseLowQuips: [
        "Mouse is getting hungry — grab the cable on your next break.",
        "Running low on mouse juice. Don't get caught mid-flick.",
        "Mouse battery is dipping — future you will appreciate plugging it in.",
        "Friendly reminder: wireless mice eventually become paperweights."
    ]

    readonly property var _mouseCriticalQuips: [
        "Your mouse is literally on fumes. Plug it in!",
        "One clutch away from a wireless brick.",
        "Hope you're good with hjkl — your mouse is about to tap out.",
        "Critical mouse battery. Find the USB cable right now."
    ]

    readonly property var _mouseFinalQuips: [
        "1% left — your mouse is literally about to turn off right now!",
        "Say goodbye to your cursor. Plug it in NOW.",
        "This is it. 1% remaining. Your mouse is dying any second."
    ]

    readonly property var _headsetLowQuips: [
        "Headset is getting low — dock it on the next break.",
        "Running low on headset battery. Silence approaches.",
        "Headset battery is dipping — toss it on the base soon.",
        "Your headset would really love a quick charge soon."
    ]

    readonly property var _headsetCriticalQuips: [
        "Headset is about to flatline. Dock it!",
        "You're seconds away from vanishing mid-sentence.",
        "Your headset is clinging to life by a thread.",
        "Critical headset battery — enjoy the sudden peace and quiet."
    ]

    readonly property var _headsetFinalQuips: [
        "1% left — your headset is literally about to turn off right now!",
        "Powering down any second now. Dock it immediately!",
        "Last breath at 1%. Enjoy the sudden silence if you don't dock it now."
    ]

    function _pickQuip(list) {
        if (!list || list.length === 0)
            return "Battery is running low.";
        return list[Math.floor(Math.random() * list.length)];
    }

    function _durationForAlert(alert) {
        const base = Math.max(4000, Config.stats.batteryToastDurationMs);
        if (alert && alert.tier === "final")
            return base + 5500;
        if (alert && alert.critical)
            return base + 2500;
        return base;
    }

    function _enqueueAlert(alert) {
        // Preempt an active lower-tier alert for the same device (e.g. 5% -> 1%)
        if (!activeAlert || (activeAlert.device === alert.device && alert.tier === "final")) {
            activeAlert = alert;
            alertHideTimer.interval = _durationForAlert(alert);
            alertHideTimer.restart();
            return;
        }
        const next = [];
        for (let i = 0; i < _alertQueue.length; i++) {
            if (_alertQueue[i].device !== alert.device)
                next.push(_alertQueue[i]);
        }
        next.push(alert);
        _alertQueue = next;
    }

    function dismissAlert() {
        alertHideTimer.stop();
        if (_alertQueue.length > 0) {
            const next = _alertQueue[0];
            _alertQueue = _alertQueue.slice(1);
            activeAlert = next;
            alertHideTimer.interval = _durationForAlert(next);
            alertHideTimer.restart();
        } else {
            activeAlert = null;
        }
    }

    function _dismissForDevice(device) {
        if (_alertQueue.length > 0)
            _alertQueue = _alertQueue.filter(a => a.device !== device);
        if (activeAlert && activeAlert.device === device)
            dismissAlert();
    }

    function _evaluateDevice(device, available, charging, percent, labelName, currentTier) {
        if (!Config.stats.batteryAlerts || !available || percent < 0)
            return currentTier;

        const lowTh = Math.max(1, Config.stats.batteryLowThreshold);
        const critTh = Math.max(1, Math.min(lowTh, Config.stats.batteryCriticalThreshold));
        const finalTh = Math.max(0, Math.min(critTh, Config.stats.batteryFinalThreshold));

        if (charging) {
            _dismissForDevice(device);
            return 0;
        }

        // Hysteresis reset once battery recovers well above threshold
        let tier = currentTier;
        if (tier === 3 && percent > finalTh + 3)
            tier = percent <= critTh ? 2 : (percent <= lowTh ? 1 : 0);
        if (tier === 2 && percent > critTh + 5)
            tier = percent <= lowTh ? 1 : 0;
        if (tier === 1 && percent > lowTh + 5)
            tier = 0;

        if (percent <= finalTh && tier < 3) {
            _enqueueAlert({
                device: device,
                name: labelName,
                glyph: device === "mouse" ? "󰍽" : "󰋋",
                percent: percent,
                tier: "final",
                critical: true,
                quip: _pickQuip(device === "mouse" ? _mouseFinalQuips : _headsetFinalQuips)
            });
            return 3;
        }

        if (percent <= critTh && tier < 2) {
            _enqueueAlert({
                device: device,
                name: labelName,
                glyph: device === "mouse" ? "󰍽" : "󰋋",
                percent: percent,
                tier: "critical",
                critical: true,
                quip: _pickQuip(device === "mouse" ? _mouseCriticalQuips : _headsetCriticalQuips)
            });
            return 2;
        }

        if (percent <= lowTh && tier < 1) {
            _enqueueAlert({
                device: device,
                name: labelName,
                glyph: device === "mouse" ? "󰍽" : "󰋋",
                percent: percent,
                tier: "low",
                critical: false,
                quip: _pickQuip(device === "mouse" ? _mouseLowQuips : _headsetLowQuips)
            });
            return 1;
        }

        return tier;
    }

    function _checkMouseAlerts() {
        if (!Config.stats.showMouseBattery)
            return;
        _mouseNotifiedTier = _evaluateDevice(
            "mouse", hasMouse, mouseCharging, mousePercent, mouseName, _mouseNotifiedTier
        );
    }

    function _checkHeadsetAlerts() {
        if (!Config.stats.showHeadsetBattery)
            return;
        _headsetNotifiedTier = _evaluateDevice(
            "headset", hasHeadset, headsetCharging, headsetPercent, headsetName, _headsetNotifiedTier
        );
    }

    // Preview helper for IPC testing (device: "mouse"|"headset", tier: "low"|"critical"|"final")
    function triggerTestAlert(device, tier) {
        const dev = String(device || "headset").toLowerCase() === "mouse" ? "mouse" : "headset";
        const t = String(tier || "low").toLowerCase();
        const isFinal = t === "final";
        const isCrit = isFinal || t === "critical";
        const pct = isFinal
            ? Config.stats.batteryFinalThreshold
            : (isCrit ? Config.stats.batteryCriticalThreshold : Config.stats.batteryLowThreshold);
        const quips = dev === "mouse"
            ? (isFinal ? _mouseFinalQuips : (isCrit ? _mouseCriticalQuips : _mouseLowQuips))
            : (isFinal ? _headsetFinalQuips : (isCrit ? _headsetCriticalQuips : _headsetLowQuips));
        _enqueueAlert({
            device: dev,
            name: dev === "mouse" ? mouseName : headsetName,
            glyph: dev === "mouse" ? "󰍽" : "󰋋",
            percent: pct,
            tier: isFinal ? "final" : (isCrit ? "critical" : "low"),
            critical: isCrit,
            quip: _pickQuip(quips)
        });
    }

    onMousePercentChanged: _checkMouseAlerts()
    onMouseChargingChanged: _checkMouseAlerts()
    onHasMouseChanged: _checkMouseAlerts()

    onHeadsetPercentChanged: _checkHeadsetAlerts()
    onHeadsetChargingChanged: _checkHeadsetAlerts()
    onHasHeadsetChanged: _checkHeadsetAlerts()

    Timer {
        id: alertHideTimer
        interval: Math.max(4000, Config.stats.batteryToastDurationMs)
        repeat: false
        onTriggered: root.dismissAlert()
    }

    Process {
        id: headsetProc
        command: ["headsetcontrol", "-b", "-o", "json"]

        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const raw = text.trim();
                if (!raw) {
                    root._hcAvailable = false;
                    root._hcPercent = -1;
                    root._hcCharging = false;
                    return;
                }
                try {
                    const parsed = JSON.parse(raw);
                    const devs = parsed.devices || [];
                    for (let i = 0; i < devs.length; i++) {
                        const bat = devs[i] && devs[i].battery;
                        if (!bat)
                            continue;
                        if (bat.status === "BATTERY_AVAILABLE" || bat.status === "BATTERY_CHARGING") {
                            root._hcAvailable = true;
                            root._hcName = (devs[i].device || "Headset");
                            root._hcCharging = bat.status === "BATTERY_CHARGING";
                            root._hcPercent = typeof bat.level === "number" && bat.level >= 0
                                ? Math.max(0, Math.min(100, Math.round(bat.level)))
                                : -1;
                            return;
                        }
                    }
                } catch (e) {}

                root._hcAvailable = false;
                root._hcPercent = -1;
                root._hcCharging = false;
            }
        }

        onExited: exitCode => {
            if (exitCode !== 0) {
                root._hcAvailable = false;
                root._hcPercent = -1;
                root._hcCharging = false;
            }
        }
    }

    Timer {
        interval: Math.max(5000, Config.stats.headsetPollIntervalMs)
        running: Config.stats.showHeadsetBattery && !root._hasUpowerHeadset
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!headsetProc.running)
                headsetProc.running = true;
        }
    }

    // --- Laptop battery (for future use) ---
    readonly property UPowerDevice laptopBattery: (UPower.displayDevice && UPower.displayDevice.ready && UPower.displayDevice.isLaptopBattery) ? UPower.displayDevice : null
}
