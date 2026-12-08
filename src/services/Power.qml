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
    readonly property int mousePercent: {
        if (!hasMouse)
            return -1;
        const raw = mouseDevice.percentage;
        const scaled = raw <= 1.0 ? raw * 100 : raw;
        return Math.max(0, Math.min(100, Math.round(scaled)));
    }
    readonly property bool mouseCharging: hasMouse && mouseDevice.state === UPowerDeviceState.Charging
    readonly property bool mouseLow: hasMouse && !mouseCharging && mousePercent >= 0 && mousePercent <= 15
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

    readonly property bool _hasUpowerHeadset: upowerHeadset !== null && upowerHeadset.ready
    readonly property bool hasHeadset: _hasUpowerHeadset || _hcAvailable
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
    readonly property bool headsetLow: hasHeadset && !headsetCharging && headsetPercent >= 0 && headsetPercent <= 15
    readonly property string headsetLabel: {
        if (!hasHeadset)
            return "Offline";
        if (headsetPercent < 0)
            return headsetCharging ? "󰂄 Charging" : "Offline";
        return (headsetCharging ? "󰂄 " : "") + headsetPercent + "%";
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
