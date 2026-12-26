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
    property int _laptopNotifiedTier: 0
    property bool _laptopEtaWarned: false
    property var _dischargeSamples: []
    property int laptopEstimatedSeconds: -1
    property real laptopAvgWatts: 0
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

    readonly property var _laptopLowQuips: [
        "Laptop battery is getting low — time to hunt down the charger.",
        "Running on laptop reserves. Plug in before you lose your flow.",
        "Battery dipping low — grab the power brick soon."
    ]

    readonly property var _laptopCriticalQuips: [
        "Laptop battery is critical! Plug in right now.",
        "Almost out of juice — save your work and find an outlet!",
        "Living dangerously on the last few percent. Plug in!"
    ]

    readonly property var _laptopFinalQuips: [
        "1% left — your laptop is about to tap out!",
        "Final percent! Plug in immediately or brace for blackout."
    ]

    readonly property var _laptopEtaQuips: [
        "About 20 minutes of battery left at your current pace — grab the charger soon.",
        "Roughly 20 minutes until empty — good time to find an outlet.",
        "Battery runway is under 20 minutes at this load — time to plug in."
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
        // Preempt an active lower-tier alert for the same device (e.g. eta -> critical -> final)
        if (!activeAlert || (activeAlert.device === alert.device && (alert.tier === "final" || (alert.critical && !activeAlert.critical)))) {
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
        if (!Config.stats.batteryAlerts || !available)
            return currentTier;

        if (charging) {
            _dismissForDevice(device);
            return 0;
        }

        if (percent < 0)
            return currentTier;

        const lowTh = Math.max(1, Config.stats.batteryLowThreshold);
        const critTh = Math.max(1, Math.min(lowTh, Config.stats.batteryCriticalThreshold));
        const finalTh = Math.max(0, Math.min(critTh, Config.stats.batteryFinalThreshold));

        // Hysteresis reset once battery recovers well above threshold
        let tier = currentTier;
        if (tier === 3 && percent > finalTh + 3)
            tier = percent <= critTh ? 2 : (percent <= lowTh ? 1 : 0);
        if (tier === 2 && percent > critTh + 5)
            tier = percent <= lowTh ? 1 : 0;
        if (tier === 1 && percent > lowTh + 5)
            tier = 0;

        const glyphFor = dev => dev === "mouse" ? "󰍽" : (dev === "laptop" ? "󰂃" : "󰋋");
        const quipsFor = (dev, t) => {
            if (dev === "mouse")
                return t === "final" ? _mouseFinalQuips : (t === "critical" ? _mouseCriticalQuips : _mouseLowQuips);
            if (dev === "laptop")
                return t === "final" ? _laptopFinalQuips : (t === "critical" ? _laptopCriticalQuips : _laptopLowQuips);
            return t === "final" ? _headsetFinalQuips : (t === "critical" ? _headsetCriticalQuips : _headsetLowQuips);
        };

        if (percent <= finalTh && tier < 3) {
            _enqueueAlert({
                device: device,
                name: labelName,
                glyph: glyphFor(device),
                percent: percent,
                tier: "final",
                critical: true,
                quip: _pickQuip(quipsFor(device, "final"))
            });
            return 3;
        }

        if (percent <= critTh && tier < 2) {
            _enqueueAlert({
                device: device,
                name: labelName,
                glyph: glyphFor(device),
                percent: percent,
                tier: "critical",
                critical: true,
                quip: _pickQuip(quipsFor(device, "critical"))
            });
            return 2;
        }

        if (percent <= lowTh && tier < 1) {
            _enqueueAlert({
                device: device,
                name: labelName,
                glyph: glyphFor(device),
                percent: percent,
                tier: "low",
                critical: false,
                quip: _pickQuip(quipsFor(device, "low"))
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

    function _checkLaptopAlerts() {
        if (!Config.stats.showLaptopBattery)
            return;
        _laptopNotifiedTier = _evaluateDevice(
            "laptop", hasLaptopBattery, laptopCharging || laptopFull, laptopPercent, "Laptop Battery", _laptopNotifiedTier
        );
    }

    // Preview helper for IPC testing (device: "mouse"|"headset"|"laptop", tier: "eta"|"low"|"critical"|"final")
    function triggerTestAlert(device, tier) {
        const rawDev = String(device || "headset").toLowerCase();
        const dev = rawDev === "mouse" ? "mouse" : (rawDev === "laptop" ? "laptop" : "headset");
        const t = String(tier || "low").toLowerCase();
        if (dev === "laptop" && t === "eta") {
            const mins = Math.max(1, Config.stats.batteryEtaWarningMinutes);
            _enqueueAlert({
                device: "laptop",
                name: "Laptop Battery",
                glyph: "󰁻",
                percent: laptopPercent >= 0 ? laptopPercent : 18,
                tier: "eta",
                etaText: "~" + mins + "m LEFT",
                critical: false,
                quip: _pickQuip(_laptopEtaQuips)
            });
            return;
        }
        const isFinal = t === "final";
        const isCrit = isFinal || t === "critical";
        const pct = isFinal
            ? Config.stats.batteryFinalThreshold
            : (isCrit ? Config.stats.batteryCriticalThreshold : Config.stats.batteryLowThreshold);
        const quips = dev === "mouse"
            ? (isFinal ? _mouseFinalQuips : (isCrit ? _mouseCriticalQuips : _mouseLowQuips))
            : (dev === "laptop"
                ? (isFinal ? _laptopFinalQuips : (isCrit ? _laptopCriticalQuips : _laptopLowQuips))
                : (isFinal ? _headsetFinalQuips : (isCrit ? _headsetCriticalQuips : _headsetLowQuips)));
        _enqueueAlert({
            device: dev,
            name: dev === "mouse" ? mouseName : (dev === "laptop" ? "Laptop Battery" : headsetName),
            glyph: dev === "mouse" ? "󰍽" : (dev === "laptop" ? "󰂃" : "󰋋"),
            percent: pct,
            tier: isFinal ? "final" : (isCrit ? "critical" : "low"),
            critical: isCrit,
            quip: _pickQuip(quips)
        });
    }

    function _sampleLaptopDischarge() {
        if (!hasLaptopBattery || laptopCharging || laptopFull) {
            if (_dischargeSamples.length > 0)
                _dischargeSamples = [];
            if (laptopEstimatedSeconds !== -1)
                laptopEstimatedSeconds = -1;
            if (laptopAvgWatts !== 0)
                laptopAvgWatts = 0;
            _laptopEtaWarned = false;
            return;
        }

        const now = Date.now();
        const windowMs = Math.max(30, Config.stats.batteryEtaWindowSeconds) * 1000;
        const halfLifeSec = Math.max(5, Config.stats.batteryEtaHalfLifeSeconds);
        const lambda = Math.LN2 / halfLifeSec;

        const energy = laptopBattery.energy || 0;
        const rate = laptopBattery.changeRate || 0;
        const rawTte = laptopBattery.timeToEmpty || 0;
        let watts = 0;
        if (rate > 0.1 && rate < 300)
            watts = rate;
        else if (energy > 0 && rawTte > 0)
            watts = energy / (rawTte / 3600);

        // Keep only samples within the rolling window
        const kept = [];
        for (let i = 0; i < _dischargeSamples.length; i++) {
            const s = _dischargeSamples[i];
            if (now - s.t <= windowMs && now >= s.t)
                kept.push(s);
        }
        if (watts > 0.1 && watts < 300) {
            kept.push({ t: now, watts: watts, tte: rawTte > 0 ? rawTte : -1 });
        } else if (rawTte > 0) {
            kept.push({ t: now, watts: 0, tte: rawTte });
        }
        _dischargeSamples = kept;

        // Exponentially-weighted rolling average across the window (weight = e^(-ln(2) * age / halfLife))
        let wattWeightedSum = 0;
        let wattWeightTotal = 0;
        let tteWeightedSum = 0;
        let tteWeightTotal = 0;
        for (let i = 0; i < kept.length; i++) {
            const s = kept[i];
            const ageSec = Math.max(0, (now - s.t) / 1000);
            const w = Math.exp(-lambda * ageSec);
            if (s.watts > 0.1) {
                wattWeightedSum += w * s.watts;
                wattWeightTotal += w;
            }
            if (s.tte > 0) {
                tteWeightedSum += w * s.tte;
                tteWeightTotal += w;
            }
        }

        const avgW = wattWeightTotal > 0 ? (wattWeightedSum / wattWeightTotal) : 0;
        laptopAvgWatts = avgW;

        let etaSec = -1;
        if (energy > 0 && avgW > 0.1)
            etaSec = (energy / avgW) * 3600;
        else if (tteWeightTotal > 0)
            etaSec = tteWeightedSum / tteWeightTotal;
        else if (rawTte > 0)
            etaSec = rawTte;

        laptopEstimatedSeconds = etaSec > 0 ? Math.round(etaSec) : -1;
        _checkLaptopEtaAlert();
    }

    function _checkLaptopEtaAlert() {
        const warnMin = Config.stats.batteryEtaWarningMinutes;
        if (!Config.stats.batteryAlerts || !Config.stats.showLaptopBattery || warnMin <= 0)
            return;
        if (!hasLaptopBattery || laptopCharging || laptopFull || laptopEstimatedSeconds <= 0)
            return;

        const warnSec = warnMin * 60;
        const resetSec = (warnMin + 5) * 60;

        // Hysteresis: re-arm only if estimated runtime recovers well above threshold
        if (_laptopEtaWarned && laptopEstimatedSeconds > resetSec) {
            _laptopEtaWarned = false;
            return;
        }

        // Wait for a few samples to settle after unplugging, unless already at/below low %
        const settled = _dischargeSamples.length >= 3 || laptopPercent <= Config.stats.batteryLowThreshold;
        if (!settled || _laptopEtaWarned || laptopCritical || laptopFinal)
            return;

        if (laptopEstimatedSeconds <= warnSec) {
            _laptopEtaWarned = true;
            const formatted = _formatDurationSeconds(laptopEstimatedSeconds);
            _enqueueAlert({
                device: "laptop",
                name: "Laptop Battery",
                glyph: "󰁻",
                percent: laptopPercent,
                tier: "eta",
                etaText: "~" + formatted + " LEFT",
                critical: false,
                quip: _pickQuip(_laptopEtaQuips)
            });
        }
    }

    onMousePercentChanged: _checkMouseAlerts()
    onMouseChargingChanged: _checkMouseAlerts()
    onHasMouseChanged: _checkMouseAlerts()

    onHeadsetPercentChanged: _checkHeadsetAlerts()
    onHeadsetChargingChanged: _checkHeadsetAlerts()
    onHasHeadsetChanged: _checkHeadsetAlerts()

    function _syncAutoPowerSaver() {
        if (!Config.stats.autoPowerSaverOnBattery || !powerProfilesAvailable || !hasLaptopBattery)
            return;
        if (laptopCharging || laptopFull) {
            if (powerProfile === PowerProfile.PowerSaver)
                setPowerProfile(PowerProfile.Balanced);
        } else {
            setPowerProfile(PowerProfile.PowerSaver);
        }
    }

    onLaptopPercentChanged: _checkLaptopAlerts()
    onLaptopChargingChanged: {
        _checkLaptopAlerts();
        _sampleLaptopDischarge();
        _syncAutoPowerSaver();
    }
    onLaptopFullChanged: {
        _checkLaptopAlerts();
        _sampleLaptopDischarge();
        _syncAutoPowerSaver();
    }
    onHasLaptopBatteryChanged: {
        _checkLaptopAlerts();
        _sampleLaptopDischarge();
        _syncAutoPowerSaver();
    }

    Component.onCompleted: Qt.callLater(() => _syncAutoPowerSaver())

    Timer {
        id: laptopEtaTimer
        interval: 10000
        running: root.hasLaptopBattery && !root.laptopCharging && !root.laptopFull
        repeat: true
        triggeredOnStart: true
        onTriggered: root._sampleLaptopDischarge()
    }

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

    // --- Laptop battery (UPower) ---
    readonly property UPowerDevice laptopBattery: {
        if (UPower.displayDevice && UPower.displayDevice.ready && UPower.displayDevice.isLaptopBattery)
            return UPower.displayDevice;
        const devices = UPower.devices.values;
        for (let i = 0; i < devices.length; i++) {
            const dev = devices[i];
            if (dev && dev.ready && dev.isPresent && dev.powerSupply && dev.type === UPowerDeviceType.Battery)
                return dev;
        }
        return null;
    }

    readonly property bool hasLaptopBattery: laptopBattery !== null && laptopBattery.ready && laptopBattery.isPresent
    readonly property int laptopPercent: {
        if (!hasLaptopBattery)
            return -1;
        const raw = laptopBattery.percentage;
        const scaled = raw <= 1.0 ? raw * 100 : raw;
        return Math.max(0, Math.min(100, Math.round(scaled)));
    }
    readonly property bool laptopCharging: hasLaptopBattery
        && (laptopBattery.state === UPowerDeviceState.Charging
            || laptopBattery.state === UPowerDeviceState.PendingCharge)
    readonly property bool laptopFull: hasLaptopBattery
        && (laptopBattery.state === UPowerDeviceState.FullyCharged
            || (laptopCharging && laptopPercent >= 100))
    readonly property bool laptopLow: hasLaptopBattery && !laptopCharging && !laptopFull
        && laptopPercent >= 0 && laptopPercent <= Config.stats.batteryLowThreshold
    readonly property bool laptopCritical: hasLaptopBattery && !laptopCharging && !laptopFull
        && laptopPercent >= 0 && laptopPercent <= Config.stats.batteryCriticalThreshold
    readonly property bool laptopFinal: hasLaptopBattery && !laptopCharging && !laptopFull
        && laptopPercent >= 0 && laptopPercent <= Config.stats.batteryFinalThreshold

    readonly property string laptopIcon: {
        if (!hasLaptopBattery)
            return "󰂑";
        const p = laptopPercent;
        if (laptopCharging || laptopFull) {
            if (p >= 95) return "󰂅";
            if (p >= 85) return "󰂋";
            if (p >= 75) return "󰂊";
            if (p >= 65) return "󰢞";
            if (p >= 55) return "󰂉";
            if (p >= 45) return "󰢝";
            if (p >= 35) return "󰂈";
            if (p >= 25) return "󰂇";
            if (p >= 15) return "󰂆";
            return "󰢜";
        }
        if (p >= 95) return "󰁹";
        if (p >= 85) return "󰂂";
        if (p >= 75) return "󰂁";
        if (p >= 65) return "󰂀";
        if (p >= 55) return "󰁿";
        if (p >= 45) return "󰁾";
        if (p >= 35) return "󰁽";
        if (p >= 25) return "󰁼";
        if (p >= 15) return "󰁻";
        if (p >= 5) return "󰁺";
        return "󰂃";
    }

    readonly property string laptopLabel: hasLaptopBattery ? (laptopPercent + "%") : ""

    readonly property int laptopHealthPercent: {
        if (!hasLaptopBattery || !laptopBattery.healthSupported)
            return -1;
        const h = laptopBattery.healthPercentage;
        if (isNaN(h) || h <= 0)
            return -1;
        return Math.round(h <= 1.0 ? h * 100 : h);
    }

    readonly property real laptopLiveWatts: {
        if (!hasLaptopBattery)
            return 0;
        if (!laptopCharging && !laptopFull && laptopAvgWatts > 0.1)
            return laptopAvgWatts;
        const r = laptopBattery.changeRate || 0;
        return (r > 0.05 && r < 300) ? r : 0;
    }

    readonly property string laptopWattsLabel: {
        if (laptopLiveWatts <= 0.05)
            return "";
        return laptopLiveWatts.toFixed(1) + " W";
    }

    function _formatDurationSeconds(sec) {
        if (!sec || sec <= 0)
            return "";
        const totalMins = Math.round(sec / 60);
        if (totalMins < 1)
            return "<1m";
        const hrs = Math.floor(totalMins / 60);
        const mins = totalMins % 60;
        if (hrs <= 0)
            return mins + "m";
        return mins > 0 ? (hrs + "h " + mins + "m") : (hrs + "h");
    }

    readonly property string laptopStatusDetail: {
        if (!hasLaptopBattery)
            return "";
        if (laptopFull)
            return "Full";
        if (laptopCharging) {
            const rem = _formatDurationSeconds(laptopBattery.timeToFull);
            return rem ? ("Charging · " + rem) : "Charging";
        }
        const secs = laptopEstimatedSeconds > 0 ? laptopEstimatedSeconds : laptopBattery.timeToEmpty;
        const rem = _formatDurationSeconds(secs);
        return rem ? (rem + " left") : "Discharging";
    }

    // --- Power Profiles (power-profiles-daemon via Quickshell PowerProfiles) ---
    property bool _ppdDetected: false
    readonly property bool powerProfilesAvailable: _ppdDetected || PowerProfiles.hasPerformanceProfile
    readonly property int powerProfile: PowerProfiles.profile
    readonly property bool hasPerformanceProfile: PowerProfiles.hasPerformanceProfile

    readonly property string powerProfileKey: {
        if (powerProfile === PowerProfile.PowerSaver)
            return "power-saver";
        if (powerProfile === PowerProfile.Performance)
            return "performance";
        return "balanced";
    }

    readonly property string powerProfileLabel: {
        if (powerProfile === PowerProfile.PowerSaver)
            return "Power Saver";
        if (powerProfile === PowerProfile.Performance)
            return "Performance";
        return "Normal";
    }

    readonly property string powerProfileIcon: {
        if (powerProfile === PowerProfile.PowerSaver)
            return "󰌪";
        if (powerProfile === PowerProfile.Performance)
            return "󰓅";
        return "󰾅";
    }

    function setPowerProfile(profile) {
        if (!powerProfilesAvailable)
            return;
        if (profile === PowerProfile.Performance && !PowerProfiles.hasPerformanceProfile)
            return;
        PowerProfiles.profile = profile;
    }

    function setPowerProfileByName(name) {
        const key = String(name || "").toLowerCase().trim();
        if (key === "power-saver" || key === "powersaver" || key === "saver")
            setPowerProfile(PowerProfile.PowerSaver);
        else if (key === "performance" || key === "perf")
            setPowerProfile(PowerProfile.Performance);
        else if (key === "balanced" || key === "normal")
            setPowerProfile(PowerProfile.Balanced);
    }

    function cyclePowerProfile(delta) {
        if (!powerProfilesAvailable)
            return;
        const modes = PowerProfiles.hasPerformanceProfile
            ? [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance]
            : [PowerProfile.PowerSaver, PowerProfile.Balanced];
        const idx = modes.indexOf(PowerProfiles.profile);
        const step = (delta === undefined || delta === 0) ? 1 : (delta > 0 ? 1 : -1);
        const nextIdx = ((idx < 0 ? 0 : idx) + step + modes.length) % modes.length;
        PowerProfiles.profile = modes[nextIdx];
    }

    Process {
        id: ppdDetectProc
        command: ["powerprofilesctl", "list"]
        running: true
        onExited: exitCode => {
            if (exitCode === 0)
                root._ppdDetected = true;
        }
    }
}
