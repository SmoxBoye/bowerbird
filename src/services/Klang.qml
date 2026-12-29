pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    signal snapshotUpdated()
    signal eventReceived(var event)

    readonly property string socketPath: {
        const override = Quickshell.env("KLANG_CONTROL_SOCKET");
        if (override && override.length > 0)
            return override;
        const runtimeDir = Quickshell.env("XDG_RUNTIME_DIR");
        if (runtimeDir && runtimeDir.length > 0)
            return runtimeDir + "/klang/control.sock";
        return "";
    }

    property bool connected: false
    property bool pipewireConnected: false
    property int revision: 0
    property string activeProfile: ""
    property var status: ({})
    property int defaultSinkId: -1
    property int defaultSourceId: -1
    property var nodes: []
    property var links: []
    property var virtualNodes: []
    property var apps: []
    property var profiles: []

    readonly property bool ready: connected && pipewireConnected

    readonly property var nodesById: {
        const map = {};
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (n && n.id !== undefined)
                map[n.id] = n;
        }
        return map;
    }

    readonly property var nodesByName: {
        const map = {};
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (n && n.name)
                map[n.name] = n;
        }
        return map;
    }

    readonly property var virtualByNodeId: {
        const map = {};
        for (let i = 0; i < virtualNodes.length; i++) {
            const v = virtualNodes[i];
            if (v && v.node_id !== undefined && v.node_id !== null)
                map[v.node_id] = v;
        }
        return map;
    }

    readonly property var virtualById: {
        const map = {};
        for (let i = 0; i < virtualNodes.length; i++) {
            const v = virtualNodes[i];
            if (v && v.id)
                map[v.id] = v;
        }
        return map;
    }

    readonly property var appsByNodeId: {
        const map = {};
        for (let i = 0; i < apps.length; i++) {
            const a = apps[i];
            if (a && a.node_id !== undefined)
                map[a.node_id] = a;
        }
        return map;
    }

    property int _nextReqId: 1
    property var _pending: ({})
    property bool _handshaked: false
    property bool _snapshotInFlight: false
    property bool _snapshotQueued: false
    property int _reconnectDelayMs: 500
    // Remembers active slot_ids before bypassing a node's DSP chain so re-enabling
    // does not accidentally un-bypass slots the user intentionally kept disabled.
    property var _savedActiveSlots: ({})
    property var _pendingUnlinks: []

    function dbToVolume(gainDb) {
        if (gainDb === undefined || gainDb === null || isNaN(gainDb) || gainDb <= -119.5)
            return 0.0;
        return Math.max(0.0, Math.pow(10.0, gainDb / 60.0));
    }

    function volumeToDb(vol) {
        if (vol === undefined || vol === null || isNaN(vol) || vol <= 0.0001)
            return -120.0;
        const db = 60.0 * (Math.log(vol) / Math.LN10);
        return Math.max(-120.0, Math.min(18.0, db));
    }

    function nodeById(nodeId) {
        if (nodeId === undefined || nodeId === null || nodeId < 0)
            return null;
        return nodesById[nodeId] || null;
    }

    function nodeByName(name) {
        if (!name)
            return null;
        return nodesByName[name] || null;
    }

    function virtualForNode(nodeId) {
        if (nodeId === undefined || nodeId === null || nodeId < 0)
            return null;
        return virtualByNodeId[nodeId] || null;
    }

    function dspChainForNode(nodeId) {
        const v = virtualForNode(nodeId);
        if (v && Array.isArray(v.dsp_chain))
            return v.dsp_chain;
        const n = nodeById(nodeId);
        if (n && Array.isArray(n.dsp_chain))
            return n.dsp_chain;
        return [];
    }

    function hasDsp(nodeId) {
        return dspChainForNode(nodeId).length > 0;
    }

    function dspActive(nodeId) {
        const chain = dspChainForNode(nodeId);
        for (let i = 0; i < chain.length; i++) {
            if (chain[i] && !chain[i].bypassed)
                return true;
        }
        return false;
    }

    function dspTargetKey(nodeId) {
        const v = virtualForNode(nodeId);
        if (v && v.id)
            return v.id;
        const n = nodeById(nodeId);
        if (n && n.name)
            return n.name;
        return String(nodeId);
    }

    function mixerTargetKey(nodeId) {
        const v = virtualForNode(nodeId);
        if (v && v.id)
            return v.id;
        return String(nodeId);
    }

    function callRpc(method, params, onResult, onError) {
        if (!sock.connected) {
            if (onError)
                onError({ code: -1, message: "klangd socket disconnected" });
            return -1;
        }
        const id = _nextReqId++;
        const payload = {
            jsonrpc: "2.0",
            id: id,
            method: method
        };
        if (params !== undefined && params !== null)
            payload.params = params;

        _pending[id] = {
            method: method,
            onResult: onResult || null,
            onError: onError || null,
            ts: Date.now()
        };
        try {
            sock.write(JSON.stringify(payload) + "\n");
            sock.flush();
        } catch (e) {
            delete _pending[id];
            if (onError)
                onError({ code: -1, message: String(e) });
            return -1;
        }
        return id;
    }

    function _clearPending() {
        const keys = Object.keys(_pending);
        for (let i = 0; i < keys.length; i++) {
            const entry = _pending[keys[i]];
            if (entry && entry.onError)
                entry.onError({ code: -1, message: "connection closed" });
        }
        _pending = {};
    }

    function _resetConnectionState() {
        _handshaked = false;
        _snapshotInFlight = false;
        _snapshotQueued = false;
        connected = false;
        pipewireConnected = false;
        _clearPending();
    }

    function _scheduleReconnect() {
        if (!socketPath)
            return;
        if (!reconnectTimer.running) {
            reconnectTimer.interval = _reconnectDelayMs;
            reconnectTimer.restart();
            _reconnectDelayMs = Math.min(5000, _reconnectDelayMs * 2);
        }
    }

    function _connect() {
        if (!socketPath)
            return;
        if (sock.connected)
            return;
        sock.connected = true;
    }

    function _onSocketConnected() {
        reconnectTimer.stop();
        _reconnectDelayMs = 500;
        _handshaked = false;
        _snapshotInFlight = false;
        _snapshotQueued = false;

        callRpc("system.hello", {
            protocol: "1.0",
            client: "bowerbird",
            source: "control"
        }, () => {
            _handshaked = true;
            callRpc("events.subscribe", {
                topics: ["graph", "virtual", "route", "mixer", "dsp", "profile", "status"]
            });
            refreshSnapshot();
        }, () => {
            sock.connected = false;
        });
    }

    function _applySnapshot(snap) {
        if (!snap || typeof snap !== "object")
            return;
        const st = snap.status || {};
        status = st;
        revision = typeof snap.revision === "number" ? snap.revision : (st.revision || 0);
        pipewireConnected = !!st.pipewire_connected;
        activeProfile = String(st.active_profile || "");
        defaultSinkId = (snap.default_sink !== undefined && snap.default_sink !== null) ? Number(snap.default_sink) : -1;
        defaultSourceId = (snap.default_source !== undefined && snap.default_source !== null) ? Number(snap.default_source) : -1;
        nodes = Array.isArray(snap.nodes) ? snap.nodes : [];
        links = Array.isArray(snap.links) ? snap.links : [];
        virtualNodes = Array.isArray(snap.virtual_nodes) ? snap.virtual_nodes : [];
        apps = Array.isArray(snap.apps) ? snap.apps : [];
        profiles = Array.isArray(snap.profiles) ? snap.profiles : [];
        if (!connected)
            connected = true;
        snapshotUpdated();
    }

    function refreshSnapshot() {
        if (!sock.connected || !_handshaked)
            return;
        if (_snapshotInFlight) {
            _snapshotQueued = true;
            return;
        }
        _snapshotInFlight = true;
        _snapshotQueued = false;
        callRpc("system.snapshot", null, result => {
            _snapshotInFlight = false;
            _applySnapshot(result);
            if (_snapshotQueued) {
                _snapshotQueued = false;
                snapshotDebounceTimer.restart();
            }
        }, () => {
            _snapshotInFlight = false;
        });
    }

    function _handleLine(rawLine) {
        const line = String(rawLine || "").trim();
        if (!line)
            return;
        let msg = null;
        try {
            msg = JSON.parse(line);
        } catch (e) {
            return;
        }
        if (!msg || typeof msg !== "object")
            return;

        if (msg.method === "events.notify") {
            const evt = msg.params || {};
            eventReceived(evt);
            snapshotDebounceTimer.restart();
            return;
        }

        if (msg.id !== undefined && msg.id !== null) {
            const entry = _pending[msg.id];
            if (entry) {
                delete _pending[msg.id];
                if (msg.error) {
                    if (entry.onError)
                        entry.onError(msg.error);
                } else if (entry.onResult) {
                    entry.onResult(msg.result);
                }
            }
        }
    }

    // --- High-level mutation helpers ---

    function setDefault(kind, nodeId) {
        if (!ready || nodeId === undefined || nodeId === null || nodeId < 0)
            return false;
        callRpc("graph.set_default", {
            kind: kind,
            node_id: Number(nodeId)
        }, () => snapshotDebounceTimer.restart());
        return true;
    }

    function setNodeVolume(nodeId, vol, unmuteIfPositive) {
        if (!ready || nodeId === undefined || nodeId === null || nodeId < 0)
            return false;
        const n = nodeById(nodeId);
        const gainDb = volumeToDb(vol);
        const shouldUnmute = !!unmuteIfPositive && vol > 0.0001 && n && n.muted;

        if (n && (n.kind === "stream_out" || n.kind === "stream_in")) {
            const params = {
                node_id: Number(nodeId),
                gain_db: gainDb
            };
            if (shouldUnmute)
                params.mute = "disable";
            callRpc("graph.set_node_volume", params, () => snapshotDebounceTimer.restart());
            return true;
        }

        const target = mixerTargetKey(nodeId);
        if (shouldUnmute) {
            callRpc("history.batch", {
                label: "Adjust volume and unmute",
                operations: [
                    { method: "mixer.set_gain", params: { target: target, gain_db: gainDb } },
                    { method: "mixer.set_mute", params: { target: target, action: "disable" } }
                ]
            }, () => snapshotDebounceTimer.restart());
        } else {
            callRpc("mixer.set_gain", {
                target: target,
                gain_db: gainDb
            }, () => snapshotDebounceTimer.restart());
        }
        return true;
    }

    function setNodeMute(nodeId, action) {
        if (!ready || nodeId === undefined || nodeId === null || nodeId < 0)
            return false;
        const act = action || "toggle";
        const n = nodeById(nodeId);
        if (n && (n.kind === "stream_out" || n.kind === "stream_in")) {
            callRpc("graph.set_node_volume", {
                node_id: Number(nodeId),
                mute: act
            }, () => snapshotDebounceTimer.restart());
            return true;
        }
        callRpc("mixer.set_mute", {
            target: mixerTargetKey(nodeId),
            action: act
        }, () => snapshotDebounceTimer.restart());
        return true;
    }

    function _outgoingTargetsForNode(nodeId) {
        const targets = [];
        const seen = {};
        const app = appsByNodeId[nodeId];
        if (app && app.target_node_id !== undefined && app.target_node_id !== null) {
            const tid = Number(app.target_node_id);
            seen[tid] = true;
            targets.push(tid);
        }
        for (let i = 0; i < links.length; i++) {
            const l = links[i];
            if (!l || Number(l.output_node) !== Number(nodeId))
                continue;
            const inId = Number(l.input_node);
            if (!seen[inId]) {
                seen[inId] = true;
                targets.push(inId);
            }
        }
        return targets;
    }

    function unlinkStream(appNodeId, keepTargetNodeId) {
        if (!ready || appNodeId === undefined || appNodeId === null || appNodeId < 0)
            return false;
        const targets = _outgoingTargetsForNode(appNodeId);
        let unlinked = false;
        for (let i = 0; i < targets.length; i++) {
            const tid = targets[i];
            if (keepTargetNodeId !== undefined && keepTargetNodeId !== null && tid === Number(keepTargetNodeId))
                continue;
            callRpc("graph.unlink", {
                output_node: Number(appNodeId),
                input_node: tid
            }, () => snapshotDebounceTimer.restart());
            unlinked = true;
        }
        return unlinked;
    }

    function scheduleUnlinkStream(appNodeId, keepTargetNodeId, delayMs) {
        if (!ready || appNodeId === undefined || appNodeId === null || appNodeId < 0)
            return false;
        const list = _pendingUnlinks.slice();
        list.push({
            appNodeId: Number(appNodeId),
            keepTargetNodeId: (keepTargetNodeId !== undefined && keepTargetNodeId !== null) ? Number(keepTargetNodeId) : -1
        });
        _pendingUnlinks = list;
        deferredUnlinkTimer.interval = delayMs || 120;
        deferredUnlinkTimer.restart();
        return true;
    }

    function assignApp(appNodeId, targetNodeOrVirtualId) {
        if (!ready || appNodeId === undefined || appNodeId === null || appNodeId < 0)
            return false;
        let target = "";
        let targetNodeId = -1;
        if (typeof targetNodeOrVirtualId === "number") {
            targetNodeId = Number(targetNodeOrVirtualId);
            const v = virtualForNode(targetNodeId);
            target = (v && v.id) ? v.id : String(targetNodeId);
        } else {
            target = String(targetNodeOrVirtualId || "").trim();
            const vById = virtualById[target];
            if (vById && vById.node_id !== undefined && vById.node_id !== null)
                targetNodeId = Number(vById.node_id);
        }
        if (!target)
            return false;

        callRpc("route.assign_app", {
            app_node_id: Number(appNodeId),
            target: target,
            remember: false
        }, () => {
            // Defer unlink slightly so any legacy target.node cleanup and target.object
            // metadata update settle in PipeWire before WirePlumber re-links the stream.
            scheduleUnlinkStream(appNodeId, targetNodeId, 80);
            snapshotDebounceTimer.restart();
        });
        return true;
    }

    function toggleDspBypass(nodeId) {
        if (!ready || nodeId === undefined || nodeId === null || nodeId < 0)
            return false;
        const chain = dspChainForNode(nodeId);
        if (chain.length === 0)
            return false;

        const target = dspTargetKey(nodeId);
        const activeSlots = [];
        for (let i = 0; i < chain.length; i++) {
            if (chain[i] && !chain[i].bypassed && chain[i].slot_id)
                activeSlots.push(chain[i].slot_id);
        }

        if (activeSlots.length > 0) {
            // Remember which slots were active so re-enabling does not wake up individually bypassed slots
            const nextSaved = Object.assign({}, _savedActiveSlots);
            nextSaved[target] = activeSlots;
            _savedActiveSlots = nextSaved;
            callRpc("dsp.set_bypass", {
                target: target,
                slot_id: null,
                action: "enable"
            }, () => snapshotDebounceTimer.restart());
            return true;
        }

        // Currently all bypassed: restore saved active subset if present, else enable entire chain
        const saved = _savedActiveSlots[target];
        const validIds = {};
        for (let i = 0; i < chain.length; i++) {
            if (chain[i] && chain[i].slot_id)
                validIds[chain[i].slot_id] = true;
        }
        const toRestore = [];
        if (Array.isArray(saved)) {
            for (let j = 0; j < saved.length; j++) {
                if (validIds[saved[j]])
                    toRestore.push(saved[j]);
            }
        }

        if (toRestore.length > 0 && toRestore.length < chain.length) {
            const ops = [];
            for (let k = 0; k < toRestore.length; k++) {
                ops.push({
                    method: "dsp.set_bypass",
                    params: {
                        target: target,
                        slot_id: toRestore[k],
                        action: "disable"
                    }
                });
            }
            const nodeObj = nodeById(nodeId);
            const label = (nodeObj && nodeObj.label) ? nodeObj.label : target;
            callRpc("history.batch", {
                label: "Enable FX on " + label,
                operations: ops
            }, () => snapshotDebounceTimer.restart());
        } else {
            callRpc("dsp.set_bypass", {
                target: target,
                slot_id: null,
                action: "disable"
            }, () => snapshotDebounceTimer.restart());
        }
        return true;
    }

    function loadProfile(name) {
        if (!ready || !name)
            return false;
        callRpc("profile.load", { name: String(name) }, () => snapshotDebounceTimer.restart());
        return true;
    }

    function cycleProfile(step) {
        if (!ready || profiles.length < 2)
            return false;
        let idx = 0;
        for (let i = 0; i < profiles.length; i++) {
            if (profiles[i] && (profiles[i].active || profiles[i].name === activeProfile)) {
                idx = i;
                break;
            }
        }
        const delta = step === undefined ? 1 : step;
        const nextIdx = (idx + delta % profiles.length + profiles.length) % profiles.length;
        const next = profiles[nextIdx];
        if (!next || !next.name)
            return false;
        return loadProfile(next.name);
    }

    function statusJson() {
        return JSON.stringify({
            connected: connected,
            ready: ready,
            socketPath: socketPath,
            revision: revision,
            activeProfile: activeProfile,
            profiles: profiles.map(p => ({ name: p.name, active: !!p.active })),
            defaultSinkId: defaultSinkId,
            defaultSourceId: defaultSourceId,
            sampleRate: status.sample_rate || 0,
            quantum: status.quantum || 0,
            xruns: status.xruns || 0
        });
    }

    Socket {
        id: sock
        path: root.socketPath
        connected: false

        parser: SplitParser {
            splitMarker: "\n"
            onRead: line => root._handleLine(line)
        }

        onConnectionStateChanged: {
            if (sock.connected) {
                root._onSocketConnected();
            } else {
                root._resetConnectionState();
                root._scheduleReconnect();
            }
        }

        onError: () => {
            root._resetConnectionState();
            root._scheduleReconnect();
        }
    }

    Timer {
        id: reconnectTimer
        interval: 500
        repeat: false
        onTriggered: root._connect()
    }

    Timer {
        id: snapshotDebounceTimer
        interval: 40
        repeat: false
        onTriggered: root.refreshSnapshot()
    }

    Timer {
        id: deferredUnlinkTimer
        interval: 80
        repeat: false
        onTriggered: {
            const items = root._pendingUnlinks.slice();
            root._pendingUnlinks = [];
            for (let i = 0; i < items.length; i++) {
                const it = items[i];
                root.unlinkStream(it.appNodeId, it.keepTargetNodeId >= 0 ? it.keepTargetNodeId : null);
            }
        }
    }

    // Sweep stale pending RPC entries in case of unusual socket stalls
    Timer {
        interval: 15000
        running: root.connected
        repeat: true
        onTriggered: {
            const now = Date.now();
            const keys = Object.keys(root._pending);
            for (let i = 0; i < keys.length; i++) {
                const entry = root._pending[keys[i]];
                if (entry && (now - entry.ts) > 10000) {
                    delete root._pending[keys[i]];
                    if (entry.onError)
                        entry.onError({ code: -1, message: "request timeout" });
                }
            }
        }
    }

    Component.onCompleted: _connect()
}
