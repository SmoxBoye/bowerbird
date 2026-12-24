pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import qs.config

Singleton {
    id: root

    // =========================================================================
    // Wi-Fi & Wired (Quickshell.Networking / NetworkManager)
    // =========================================================================
    readonly property bool networkingAvailable: Networking.backend !== NetworkBackendType.None

    readonly property var wifiDevice: {
        const devs = Networking.devices ? Networking.devices.values : [];
        for (let i = 0; i < devs.length; i++) {
            const d = devs[i];
            if (d && d.type === DeviceType.Wifi)
                return d;
        }
        return null;
    }

    readonly property var wiredDevice: {
        const devs = Networking.devices ? Networking.devices.values : [];
        for (let i = 0; i < devs.length; i++) {
            const d = devs[i];
            if (d && d.type === DeviceType.Wired)
                return d;
        }
        return null;
    }

    readonly property bool hasWifi: wifiDevice !== null
    readonly property bool hasWired: wiredDevice !== null
    readonly property bool wiredConnected: hasWired && wiredDevice.connected
    readonly property int wiredLinkSpeed: hasWired ? (wiredDevice.linkSpeed || 0) : 0

    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool wifiHardwareEnabled: Networking.wifiHardwareEnabled
    readonly property bool wifiScanning: hasWifi ? wifiDevice.scannerEnabled : false
    readonly property bool wifiConnected: hasWifi && wifiDevice.connected

    readonly property var activeWifiNetwork: {
        if (!hasWifi || !wifiDevice.networks)
            return null;
        const list = wifiDevice.networks.values;
        for (let i = 0; i < list.length; i++) {
            const n = list[i];
            if (n && n.connected)
                return n;
        }
        return null;
    }

    readonly property string activeWifiSsid: activeWifiNetwork ? (activeWifiNetwork.name || "") : ""
    readonly property real activeWifiSignal: activeWifiNetwork ? activeWifiNetwork.signalStrength : 0

    readonly property bool limitedConnectivity: Networking.connectivity === NetworkConnectivity.Limited
        || Networking.connectivity === NetworkConnectivity.Portal

    property var _connectingNetwork: null
    property string wifiError: ""
    property string wifiErrorSsid: ""

    function wifiSignalIcon(strength, isConnected) {
        if (strength >= 0.75) return "󰤨";
        if (strength >= 0.50) return "󰤥";
        if (strength >= 0.25) return "󰤢";
        if (strength > 0.05) return "󰤟";
        return isConnected ? "󰤟" : "󰤯";
    }

    function wifiNeedsPassword(net) {
        if (!net)
            return false;
        if (net.known)
            return false;
        return net.security !== WifiSecurityType.Open
            && net.security !== WifiSecurityType.Owe
            && net.security !== WifiSecurityType.Unknown;
    }

    function wifiSecurityLabel(sec) {
        switch (sec) {
            case WifiSecurityType.Open: return "Open";
            case WifiSecurityType.Owe: return "OWE";
            case WifiSecurityType.Sae: return "WPA3";
            case WifiSecurityType.Wpa3SuiteB192: return "WPA3-Ent";
            case WifiSecurityType.Wpa2Psk: return "WPA2";
            case WifiSecurityType.WpaPsk: return "WPA";
            case WifiSecurityType.Wpa2Eap: return "WPA2-Ent";
            case WifiSecurityType.WpaEap: return "WPA-Ent";
            case WifiSecurityType.StaticWep:
            case WifiSecurityType.DynamicWep: return "WEP";
            default: return "";
        }
    }

    function sortedWifiNetworks() {
        if (!hasWifi || !wifiEnabled || !wifiDevice.networks)
            return [];
        const raw = wifiDevice.networks.values;
        const bySsid = {};
        const deduped = [];

        for (let i = 0; i < raw.length; i++) {
            const n = raw[i];
            if (!n || !n.name || n.name.length === 0)
                continue;
            const prev = bySsid[n.name];
            if (!prev) {
                bySsid[n.name] = n;
                deduped.push(n);
            } else {
                const preferNew = n.connected
                    || (!prev.connected && n.known && !prev.known)
                    || (!prev.connected && n.known === prev.known && n.signalStrength > prev.signalStrength);
                if (preferNew) {
                    const idx = deduped.indexOf(prev);
                    if (idx >= 0)
                        deduped[idx] = n;
                    bySsid[n.name] = n;
                }
            }
        }

        deduped.sort((a, b) => {
            if (a.connected !== b.connected)
                return a.connected ? -1 : 1;
            if (a.stateChanging !== b.stateChanging)
                return a.stateChanging ? -1 : 1;
            if (a.known !== b.known)
                return a.known ? -1 : 1;
            if (Math.abs(a.signalStrength - b.signalStrength) > 0.02)
                return b.signalStrength - a.signalStrength;
            return (a.name || "").localeCompare(b.name || "");
        });

        return deduped;
    }

    function toggleWifi() {
        if (!hasWifi || !wifiHardwareEnabled)
            return;
        Networking.wifiEnabled = !Networking.wifiEnabled;
    }

    function setWifiScan(enabled) {
        if (!hasWifi)
            return;
        wifiDevice.scannerEnabled = !!enabled && wifiEnabled;
    }

    function clearWifiError() {
        wifiError = "";
        wifiErrorSsid = "";
    }

    function connectWifi(net) {
        if (!net)
            return;
        clearWifiError();
        _connectingNetwork = net;
        net.connect();
    }

    function connectWifiWithPassword(net, psk) {
        if (!net)
            return;
        clearWifiError();
        _connectingNetwork = net;
        net.connectWithPsk(psk);
    }

    function disconnectWifi(net) {
        if (!net)
            return;
        clearWifiError();
        net.disconnect();
    }

    function forgetWifi(net) {
        if (!net)
            return;
        clearWifiError();
        net.forget();
    }

    Connections {
        target: root._connectingNetwork

        function onConnectionFailed(reason) {
            const ssid = root._connectingNetwork ? (root._connectingNetwork.name || "") : "";
            root.wifiErrorSsid = ssid;
            if (reason === ConnectionFailReason.NoSecrets || reason === ConnectionFailReason.WifiAuthTimeout)
                root.wifiError = "Authentication failed — check the password";
            else if (reason === ConnectionFailReason.WifiNetworkLost)
                root.wifiError = "Network moved out of range";
            else
                root.wifiError = "Could not connect (" + ConnectionFailReason.toString(reason) + ")";
        }

        function onConnectedChanged() {
            if (root._connectingNetwork && root._connectingNetwork.connected) {
                root.clearWifiError();
                root._connectingNetwork = null;
            }
        }
    }

    readonly property string barNetworkIcon: {
        if (wiredConnected)
            return "󰈀";
        if (!hasWifi)
            return "󰤮";
        if (!wifiEnabled)
            return "󰤮";
        if (wifiConnected)
            return wifiSignalIcon(activeWifiSignal, true);
        return "󰤭";
    }

    // =========================================================================
    // Bluetooth (Quickshell.Bluetooth / BlueZ)
    // =========================================================================
    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool hasBluetooth: btAdapter !== null
    readonly property bool bluetoothEnabled: hasBluetooth && btAdapter.enabled
    readonly property bool bluetoothDiscovering: hasBluetooth && btAdapter.discovering

    readonly property var bluetoothConnectedDevices: {
        if (!hasBluetooth || !bluetoothEnabled || !btAdapter.devices)
            return [];
        const list = btAdapter.devices.values;
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const d = list[i];
            if (d && d.connected)
                out.push(d);
        }
        return out;
    }

    readonly property int bluetoothConnectedCount: bluetoothConnectedDevices.length

    readonly property string bluetoothShortStatus: {
        if (!hasBluetooth)
            return "";
        if (!bluetoothEnabled)
            return "BT Off";
        if (bluetoothConnectedCount === 1)
            return bluetoothConnectedDevices[0].name || bluetoothConnectedDevices[0].deviceName || "Connected";
        if (bluetoothConnectedCount > 1)
            return bluetoothConnectedCount + " connected";
        return "BT On";
    }

    readonly property string barBluetoothIcon: {
        if (!hasBluetooth)
            return "";
        if (!bluetoothEnabled)
            return "󰂲";
        if (bluetoothConnectedCount > 0)
            return "󰂱";
        return "󰂯";
    }

    function btDeviceIcon(iconName) {
        const key = String(iconName || "").toLowerCase();
        if (key.includes("headset") || key.includes("headphone"))
            return "󰋋";
        if (key.includes("audio") || key.includes("speaker"))
            return "󰓃";
        if (key.includes("mouse"))
            return "󰍽";
        if (key.includes("keyboard"))
            return "󰌌";
        if (key.includes("gaming") || key.includes("joypad") || key.includes("controller"))
            return "󰊗";
        if (key.includes("phone"))
            return "󰏲";
        if (key.includes("computer") || key.includes("laptop"))
            return "󰌢";
        return "󰂯";
    }

    function btDeviceLabel(dev) {
        if (!dev)
            return "";
        return dev.name || dev.deviceName || dev.address || "Unknown device";
    }

    function _looksLikeMac(str) {
        return /^([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}$/.test(String(str || "").trim());
    }

    function sortedBluetoothDevices(includeUnpaired) {
        if (!hasBluetooth || !bluetoothEnabled || !btAdapter.devices)
            return [];
        const raw = btAdapter.devices.values;
        const out = [];
        for (let i = 0; i < raw.length; i++) {
            const d = raw[i];
            if (!d)
                continue;
            const isKnown = d.connected || d.paired || d.bonded || d.pairing;
            if (!isKnown) {
                if (!includeUnpaired)
                    continue;
                // Filter out nameless BLE beacon spam when scanning
                const label = d.name || d.deviceName || "";
                if (!label || _looksLikeMac(label))
                    continue;
            }
            out.push(d);
        }

        out.sort((a, b) => {
            if (a.connected !== b.connected)
                return a.connected ? -1 : 1;
            const aBusy = a.pairing || a.state === BluetoothDeviceState.Connecting;
            const bBusy = b.pairing || b.state === BluetoothDeviceState.Connecting;
            if (aBusy !== bBusy)
                return aBusy ? -1 : 1;
            const aPaired = a.paired || a.bonded;
            const bPaired = b.paired || b.bonded;
            if (aPaired !== bPaired)
                return aPaired ? -1 : 1;
            return btDeviceLabel(a).localeCompare(btDeviceLabel(b));
        });

        return out;
    }

    function toggleBluetooth() {
        if (!hasBluetooth)
            return;
        if (btAdapter.enabled)
            btAdapter.discovering = false;
        btAdapter.enabled = !btAdapter.enabled;
    }

    function setBluetoothDiscovery(enabled) {
        if (!hasBluetooth)
            return;
        btAdapter.discovering = !!enabled && btAdapter.enabled;
    }

    property var _pendingPairDevice: null

    function connectOrPairBluetooth(dev) {
        if (!dev)
            return;
        if (dev.connected) {
            dev.disconnect();
            return;
        }
        if (dev.paired || dev.bonded) {
            dev.connect();
        } else {
            _pendingPairDevice = dev;
            dev.pair();
        }
    }

    function forgetBluetooth(dev) {
        if (!dev)
            return;
        if (_pendingPairDevice === dev)
            _pendingPairDevice = null;
        if (dev.pairing)
            dev.cancelPair();
        dev.forget();
    }

    Connections {
        target: root._pendingPairDevice

        function onPairedChanged() {
            const d = root._pendingPairDevice;
            if (d && (d.paired || d.bonded)) {
                d.trusted = true;
                d.connect();
                root._pendingPairDevice = null;
            }
        }
    }

    function stopAllScanning() {
        setWifiScan(false);
        setBluetoothDiscovery(false);
    }

    // =========================================================================
    // VPN (NetworkManager WireGuard/VPN + WiFiman Teleport wgwfm* status)
    // =========================================================================
    property var vpnConnections: []
    property bool vpnBusy: false
    property string vpnError: ""

    readonly property var activeVpn: {
        for (let i = 0; i < vpnConnections.length; i++) {
            if (vpnConnections[i].active)
                return vpnConnections[i];
        }
        return null;
    }

    readonly property bool vpnActive: activeVpn !== null
    readonly property string activeVpnLabel: activeVpn ? activeVpn.displayName : ""
    readonly property bool hasManagedVpns: {
        for (let i = 0; i < vpnConnections.length; i++) {
            if (!vpnConnections[i].isWifiman)
                return true;
        }
        return false;
    }
    readonly property bool hasVpnSection: vpnActive || hasManagedVpns

    function refreshVpn() {
        if (!vpnPollProc.running)
            vpnPollProc.running = true;
    }

    function connectVpn(conn) {
        if (!conn || conn.isWifiman || vpnActionProc.running)
            return;
        vpnError = "";
        vpnBusy = true;
        vpnActionProc.command = ["nmcli", "connection", "up", conn.uuid || conn.name];
        vpnActionProc.running = true;
    }

    function disconnectVpn(conn) {
        if (!conn || vpnActionProc.running)
            return;
        vpnError = "";
        vpnBusy = true;
        if (conn.isWifiman && conn.device)
            vpnActionProc.command = ["nmcli", "device", "disconnect", conn.device];
        else
            vpnActionProc.command = ["nmcli", "connection", "down", conn.uuid || conn.name];
        vpnActionProc.running = true;
    }

    function togglePrimaryVpn() {
        if (activeVpn) {
            disconnectVpn(activeVpn);
            return;
        }
        for (let i = 0; i < vpnConnections.length; i++) {
            if (!vpnConnections[i].isWifiman) {
                connectVpn(vpnConnections[i]);
                return;
            }
        }
    }

    function launchWifiman() {
        wifimanLaunchProc.running = true;
    }

    Process {
        id: vpnPollProc
        command: ["nmcli", "-t", "-f", "NAME,UUID,TYPE,DEVICE,STATE", "connection", "show"]

        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const list = [];
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim();
                    if (!line)
                        continue;
                    // Split on unescaped colons from the right (4 trailing fields: UUID, TYPE, DEVICE, STATE)
                    const parts = line.split(":");
                    if (parts.length < 5)
                        continue;
                    const state = parts[parts.length - 1];
                    const device = parts[parts.length - 2];
                    const type = parts[parts.length - 3];
                    const uuid = parts[parts.length - 4];
                    const name = parts.slice(0, parts.length - 4).join(":").replace(/\\:/g, ":");

                    if (type !== "wireguard" && type !== "vpn")
                        continue;

                    const isWifiman = name.startsWith("wgwfm");
                    const active = state === "activated" || (device && device !== "--" && device.length > 0 && state !== "");
                    if (isWifiman && !active)
                        continue;

                    list.push({
                        name: name,
                        displayName: isWifiman ? ("WiFiman Teleport (" + name + ")") : name,
                        uuid: uuid,
                        type: type,
                        device: device === "--" ? "" : device,
                        active: active,
                        isWifiman: isWifiman
                    });
                }

                list.sort((a, b) => {
                    if (a.active !== b.active)
                        return a.active ? -1 : 1;
                    if (a.isWifiman !== b.isWifiman)
                        return a.isWifiman ? 1 : -1;
                    return a.displayName.localeCompare(b.displayName);
                });

                root.vpnConnections = list;
            }
        }
    }

    Process {
        id: vpnActionProc
        stderr: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const msg = text.trim();
                if (msg)
                    root.vpnError = msg.split("\n")[0];
            }
        }
        onExited: exitCode => {
            root.vpnBusy = false;
            if (exitCode === 0)
                root.vpnError = "";
            root.refreshVpn();
        }
    }

    Process {
        id: wifimanLaunchProc
        command: ["wifiman-desktop"]
    }

    Timer {
        interval: (ShellState.networkOpen || ShellState.notificationsOpen)
            ? 3000
            : Math.max(4000, Config.network.vpnPollIntervalMs)
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshVpn()
    }
}
