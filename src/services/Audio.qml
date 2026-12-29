pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.config
import "PipewireUtils.js" as PwUtils

Singleton {
    id: root

    // Emitted whenever default output or input volume/mute changes after initial hydration
    signal osdTriggered(string kind)

    property string lastOsdKind: "sink"
    property bool _sinkBaselineReady: false
    property int _lastSinkId: -1
    property real _lastSinkVol: -1
    property bool _lastSinkMuted: false

    property bool _sourceBaselineReady: false
    property int _lastSourceId: -1
    property real _lastSourceVol: -1
    property bool _lastSourceMuted: false

    PwObjectTracker {
        id: allNodesTracker
        objects: Pipewire.nodes.values
    }

    PwObjectTracker {
        id: allLinksTracker
        objects: Pipewire.links.values
    }

    PwObjectTracker {
        id: defaultsTracker
        objects: {
            const list = [];
            const seen = {};
            function add(n) {
                if (n && !seen[n.id]) {
                    seen[n.id] = true;
                    list.push(n);
                }
            }
            add(Pipewire.defaultAudioSink);
            add(Pipewire.defaultAudioSource);
            add(root.sink);
            add(root.source);
            return list;
        }
    }

    readonly property bool klangReady: Klang.ready

    readonly property var _pwNodesById: {
        const map = {};
        if (!Pipewire.ready)
            return map;
        const nodes = Pipewire.nodes.values;
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (n)
                map[n.id] = n;
        }
        return map;
    }

    readonly property var _pwNodesByName: {
        const map = {};
        if (!Pipewire.ready)
            return map;
        const nodes = Pipewire.nodes.values;
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (n && n.name)
                map[n.name] = n;
        }
        return map;
    }

    // Fold a Klang Device FX insert (klang.{sink,source}.fx.<hw>) back to its hardware PwNode
    function logicalNode(node) {
        if (!node)
            return null;
        if (PwUtils.isKlangDeviceFxInsert(node)) {
            const targetName = PwUtils.klangDeviceFxTargetName(node);
            if (targetName && _pwNodesByName[targetName])
                return _pwNodesByName[targetName];
        }
        return node;
    }

    // Resolve a hardware PwNode to its active Klang Device FX insert if one exists (PipeWire fallback)
    function routingTargetNode(node, isSource) {
        if (!node || !node.name)
            return node;
        if (PwUtils.isKlangDeviceFxInsert(node))
            return node;
        const prefix = isSource ? PwUtils.KLANG_SOURCE_FX_PREFIX : PwUtils.KLANG_SINK_FX_PREFIX;
        const insert = _pwNodesByName[prefix + node.name];
        return insert || node;
    }

    readonly property PwNode sink: {
        if (Klang.ready && Klang.defaultSinkId >= 0 && _pwNodesById[Klang.defaultSinkId])
            return _pwNodesById[Klang.defaultSinkId];
        return logicalNode(Pipewire.defaultAudioSink);
    }

    readonly property PwNode source: {
        if (Klang.ready && Klang.defaultSourceId >= 0 && _pwNodesById[Klang.defaultSourceId])
            return _pwNodesById[Klang.defaultSourceId];
        return logicalNode(Pipewire.defaultAudioSource);
    }

    readonly property PwNode _rawDefaultSource: Pipewire.defaultAudioSource

    readonly property real maxVol: Math.max(0.1, Config.audio.maxVolume)

    readonly property real sinkVolume: {
        if (sink && sink.ready && sink.audio && !isNaN(sink.audio.volume))
            return Math.max(0, sink.audio.volume);
        if (Klang.ready && sink) {
            const kn = Klang.nodeById(sink.id);
            if (kn && kn.gain_db !== undefined)
                return Klang.dbToVolume(kn.gain_db);
        }
        return 0;
    }
    readonly property int sinkPercent: Math.round(sinkVolume * 100)
    readonly property bool sinkMuted: {
        if (sink && sink.ready && sink.audio)
            return !!sink.audio.muted;
        if (Klang.ready && sink) {
            const kn = Klang.nodeById(sink.id);
            if (kn)
                return !!kn.muted;
        }
        return false;
    }
    readonly property string sinkName: displayName(sink, "Output")
    readonly property bool sinkHasFx: hasFx(sink)
    readonly property bool sinkFxActive: fxActive(sink)

    readonly property real sourceVolume: {
        if (source && source.ready && source.audio && !isNaN(source.audio.volume))
            return Math.max(0, source.audio.volume);
        if (Klang.ready && source) {
            const kn = Klang.nodeById(source.id);
            if (kn && kn.gain_db !== undefined)
                return Klang.dbToVolume(kn.gain_db);
        }
        return 0;
    }
    readonly property int sourcePercent: Math.round(sourceVolume * 100)
    readonly property bool sourceMuted: {
        const hwMuted = !!(source && source.ready && source.audio && source.audio.muted);
        const rawInsertMuted = !!(_rawDefaultSource
            && _rawDefaultSource !== source
            && PwUtils.isKlangDeviceFxInsert(_rawDefaultSource)
            && _rawDefaultSource.ready
            && _rawDefaultSource.audio
            && _rawDefaultSource.audio.muted);
        if (hwMuted || rawInsertMuted)
            return true;
        if (Klang.ready && source) {
            const kn = Klang.nodeById(source.id);
            if (kn)
                return !!kn.muted;
        }
        return false;
    }
    readonly property string sourceName: displayName(source, "Microphone")
    readonly property bool sourceHasFx: hasFx(source)
    readonly property bool sourceFxActive: fxActive(source)

    function hasFx(node) {
        if (!Klang.ready || !node)
            return false;
        return Klang.hasDsp(node.id);
    }

    function fxActive(node) {
        if (!Klang.ready || !node)
            return false;
        return Klang.dspActive(node.id);
    }

    function isVirtualBus(node) {
        if (!node)
            return false;
        if (Klang.ready && Klang.virtualForNode(node.id))
            return true;
        return PwUtils.isKlangVirtualDevice(node);
    }

    function displayName(node, fallback) {
        if (!node)
            return fallback;
        const resolved = logicalNode(node) || node;
        if (Klang.ready) {
            const v = Klang.virtualForNode(resolved.id);
            if (v && v.label)
                return v.label;
        }
        const props = resolved.properties || {};
        return resolved.description || resolved.nickname || props["node.description"] || resolved.name || fallback;
    }

    function cleanBinaryName(raw) {
        return PwUtils.cleanBinaryName(raw);
    }

    function isHiddenDeviceNode(node) {
        if (!node)
            return true;
        return PwUtils.isKlangDeviceFxInsert(node) || PwUtils.isKlangInternalFilter(node);
    }

    function isIgnoredPlaybackStream(node) {
        if (!node || isHiddenDeviceNode(node))
            return true;
        return PwUtils.isIgnoredAudioNode(node);
    }

    property var _iconCache: ({})

    function desktopEntryForNode(node) {
        if (!node)
            return null;
        const props = node.properties || {};
        const appId = String(props["application.id"] || "").trim();
        const bin = cleanBinaryName(props["application.process.binary"] || "").trim();
        const appName = String(props["application.name"] || "").trim();
        const generic = /^(webrtc\b|chromium|chrome|electron|pipewire|alsa|pulseaudio)/i;

        const candidates = [];
        if (appId)
            candidates.push(appId);
        if (bin)
            candidates.push(bin);
        if (appName && !generic.test(appName))
            candidates.push(appName);
        if (appName && generic.test(appName))
            candidates.push(appName);

        for (let i = 0; i < candidates.length; i++) {
            const c = candidates[i];
            const entry = DesktopEntries.byId(c) || DesktopEntries.heuristicLookup(c);
            if (entry)
                return entry;
        }
        return null;
    }

    function streamAppName(node) {
        if (!node)
            return "Application";
        const props = node.properties || {};
        const appName = String(props["application.name"] || "").trim();
        const bin = cleanBinaryName(props["application.process.binary"] || "").trim();
        const generic = /^(webrtc\b|chromium|chrome|electron|pipewire|alsa|pulseaudio)/i;
        const entry = desktopEntryForNode(node);

        if (appName && !generic.test(appName)) {
            if (entry && entry.name && appName === appName.toLowerCase())
                return entry.name;
            return appName;
        }
        if (entry && entry.name)
            return entry.name;
        if (bin)
            return bin === bin.toLowerCase() ? (bin.charAt(0).toUpperCase() + bin.slice(1)) : bin;
        if (appName)
            return appName;
        return node.nickname || node.description || node.name || "Application";
    }

    function streamSubtitle(node) {
        if (!node)
            return "";
        const props = node.properties || {};
        const media = String(props["media.name"] || "").trim();
        if (!media)
            return "";
        const lower = media.toLowerCase();
        if (lower === streamAppName(node).toLowerCase())
            return "";
        if (lower === "playback" || lower === "audiostream" || lower === "audio stream"
            || lower === "output" || lower === "audio" || lower === "stream")
            return "";
        return media;
    }

    function streamIcon(node) {
        if (!node)
            return "";
        const props = node.properties || {};
        const iconProp = String(props["application.icon-name"] || "").trim();
        const appId = String(props["application.id"] || "").trim();
        const bin = cleanBinaryName(props["application.process.binary"] || "").trim();
        const appName = String(props["application.name"] || "").trim();
        const cacheKey = iconProp + "|" + appId + "|" + bin + "|" + appName;
        if (_iconCache.hasOwnProperty(cacheKey))
            return _iconCache[cacheKey];

        let resolved = "";
        if (iconProp)
            resolved = Quickshell.iconPath(iconProp, true) || "";
        if (!resolved) {
            const entry = desktopEntryForNode(node);
            if (entry && entry.icon)
                resolved = Quickshell.iconPath(entry.icon, true) || "";
        }
        if (!resolved && appId)
            resolved = Quickshell.iconPath(appId, true) || "";
        if (!resolved && bin)
            resolved = Quickshell.iconPath(bin.toLowerCase(), true) || "";
        if (!resolved && appName)
            resolved = Quickshell.iconPath(appName.toLowerCase(), true) || "";

        if (resolved)
            _iconCache[cacheKey] = resolved;
        return resolved;
    }

    function isHiddenByConfig(node, patterns) {
        if (!node || !patterns || patterns.length === 0)
            return false;
        const label = displayName(node, "");
        for (let i = 0; i < patterns.length; i++) {
            const pat = patterns[i];
            if (_matchesPattern(node.name, pat) || _matchesPattern(label, pat))
                return true;
        }
        return false;
    }

    readonly property var sinks: {
        if (!Pipewire.ready)
            return [];
        const nodes = Pipewire.nodes.values;
        const hidden = Config.audio.hiddenSinks || [];
        const out = [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (!n || !n.ready || n.isStream)
                continue;
            const props = n.properties || {};
            const mc = String(props["media.class"] || "");
            if (mc !== "Audio/Sink" && n.type !== PwNodeType.AudioSink)
                continue;
            if (isHiddenDeviceNode(n))
                continue;
            if (isHiddenByConfig(n, hidden) && (!sink || n.id !== sink.id))
                continue;
            out.push(n);
        }
        out.sort((a, b) => displayName(a, "").localeCompare(displayName(b, "")));
        return out;
    }

    readonly property var sources: {
        if (!Pipewire.ready)
            return [];
        const nodes = Pipewire.nodes.values;
        const hidden = Config.audio.hiddenSources || [];
        const out = [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (!n || !n.ready || n.isStream)
                continue;
            const props = n.properties || {};
            const mc = String(props["media.class"] || "");
            if (mc !== "Audio/Source" && mc !== "Audio/Source/Virtual" && n.type !== PwNodeType.AudioSource)
                continue;
            if (isHiddenDeviceNode(n))
                continue;
            if (isHiddenByConfig(n, hidden) && (!source || n.id !== source.id))
                continue;
            out.push(n);
        }
        out.sort((a, b) => displayName(a, "").localeCompare(displayName(b, "")));
        return out;
    }

    readonly property var playbackStreams: {
        if (!Pipewire.ready)
            return [];
        const nodes = Pipewire.nodes.values;
        const out = [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (!n || !n.ready)
                continue;
            const props = n.properties || {};
            const mc = String(props["media.class"] || "");
            const isOutStream = mc === "Stream/Output/Audio"
                || (n.isStream && n.type === PwNodeType.AudioOutStream);
            if (!isOutStream)
                continue;
            if (isIgnoredPlaybackStream(n))
                continue;
            out.push(n);
        }
        out.sort((a, b) => {
            const cmp = streamAppName(a).localeCompare(streamAppName(b));
            if (cmp !== 0)
                return cmp;
            const subCmp = streamSubtitle(a).localeCompare(streamSubtitle(b));
            if (subCmp !== 0)
                return subCmp;
            return a.id - b.id;
        });
        return out;
    }

    // Reactive map: playback stream node.id -> resolved target Audio/Sink PwNode
    readonly property var streamSinkMap: {
        const map = {};
        if (!Pipewire.ready)
            return map;

        // First: use Klang's authoritative folded routing map when available
        if (Klang.ready) {
            const apps = Klang.apps;
            for (let a = 0; a < apps.length; a++) {
                const app = apps[a];
                if (!app || app.direction !== "stream_out")
                    continue;
                if (app.target_node_id !== undefined && app.target_node_id !== null) {
                    const targetPw = _pwNodesById[app.target_node_id];
                    if (targetPw)
                        map[app.node_id] = logicalNode(targetPw) || targetPw;
                }
            }
        }

        // Second: PipeWire links (fills any streams not yet in Klang snapshot or when Klang is offline)
        const links = Pipewire.links.values;
        const isActiveForId = {};
        for (let j = 0; j < links.length; j++) {
            const lnk = links[j];
            if (!lnk || !lnk.source || !lnk.target)
                continue;
            const state = lnk.state;
            const src = lnk.source;
            const dst = lnk.target;
            if (!src.ready || !dst.ready)
                continue;
            if (map[src.id] && !isActiveForId.hasOwnProperty(src.id))
                continue;

            const srcProps = src.properties || {};
            const srcClass = String(srcProps["media.class"] || "");
            const isOutStream = srcClass === "Stream/Output/Audio"
                || (src.isStream && src.type === PwNodeType.AudioOutStream);
            if (!isOutStream)
                continue;

            const dstProps = dst.properties || {};
            const dstClass = String(dstProps["media.class"] || "");
            const dstIsSink = dstClass === "Audio/Sink" || dst.type === PwNodeType.AudioSink || dst.isSink;
            if (!dstIsSink)
                continue;

            const active = state === PwLinkState.Active;
            if (map[src.id] && isActiveForId[src.id] && !active)
                continue;

            const resolvedDst = logicalNode(dst);
            if (resolvedDst) {
                map[src.id] = resolvedDst;
                isActiveForId[src.id] = active;
            }
        }
        return map;
    }

    function streamSink(node) {
        if (!node)
            return root.sink;
        return streamSinkMap[node.id] || root.sink;
    }

    function streamSinkName(node) {
        return displayName(streamSink(node), sinkName);
    }

    function streamVolume(node) {
        return (node && node.ready && node.audio && !isNaN(node.audio.volume))
            ? Math.max(0, node.audio.volume)
            : 0;
    }

    function streamPercent(node) {
        return Math.round(streamVolume(node) * 100);
    }

    function streamMuted(node) {
        return !!(node && node.ready && node.audio && node.audio.muted);
    }

    function clampVolume(v) {
        return Math.max(0, Math.min(maxVol, v));
    }

    function setSinkVolume(v) {
        const clamped = clampVolume(v);
        if (Klang.ready && sink) {
            Klang.setNodeVolume(sink.id, clamped, true);
            return;
        }
        if (sink && sink.ready && sink.audio) {
            sink.audio.volume = clamped;
            if (clamped > 0 && sink.audio.muted)
                sink.audio.muted = false;
            return;
        }
        Quickshell.execDetached(["wpctl", "set-volume", "-l", String(maxVol), "@DEFAULT_AUDIO_SINK@", clamped.toFixed(2)]);
    }

    function adjustSinkVolume(deltaPercent) {
        setSinkVolume(sinkVolume + (deltaPercent / 100.0));
    }

    function toggleSinkMute() {
        if (Klang.ready && sink) {
            Klang.setNodeMute(sink.id, "toggle");
            return;
        }
        if (sink && sink.ready && sink.audio) {
            sink.audio.muted = !sink.audio.muted;
            return;
        }
        Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
    }

    function setSourceVolume(v) {
        const clamped = clampVolume(v);
        if (Klang.ready && source) {
            Klang.setNodeVolume(source.id, clamped, true);
            if (clamped > 0 && _rawDefaultSource && _rawDefaultSource !== source
                && PwUtils.isKlangDeviceFxInsert(_rawDefaultSource)
                && _rawDefaultSource.ready && _rawDefaultSource.audio && _rawDefaultSource.audio.muted) {
                _rawDefaultSource.audio.muted = false;
            }
            return;
        }
        if (source && source.ready && source.audio) {
            source.audio.volume = clamped;
            if (clamped > 0 && source.audio.muted)
                source.audio.muted = false;
            return;
        }
        Quickshell.execDetached(["wpctl", "set-volume", "-l", String(maxVol), "@DEFAULT_AUDIO_SOURCE@", clamped.toFixed(2)]);
    }

    function adjustSourceVolume(deltaPercent) {
        setSourceVolume(sourceVolume + (deltaPercent / 100.0));
    }

    function toggleSourceMute() {
        const currentlyMuted = sourceMuted;
        const targetMuted = !currentlyMuted;

        // If an external tool muted the raw klang.source.fx.* insert, clear it when unmuting
        if (!targetMuted && _rawDefaultSource && _rawDefaultSource !== source
            && PwUtils.isKlangDeviceFxInsert(_rawDefaultSource)
            && _rawDefaultSource.ready && _rawDefaultSource.audio && _rawDefaultSource.audio.muted) {
            _rawDefaultSource.audio.muted = false;
        }

        if (Klang.ready && source) {
            Klang.setNodeMute(source.id, targetMuted ? "enable" : "disable");
            return;
        }
        if (source && source.ready && source.audio) {
            source.audio.muted = targetMuted;
            return;
        }
        Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"]);
    }

    function setStreamVolume(node, v) {
        if (!node)
            return;
        const clamped = clampVolume(v);
        if (Klang.ready) {
            Klang.setNodeVolume(node.id, clamped, true);
            return;
        }
        if (node.ready && node.audio) {
            node.audio.volume = clamped;
            if (clamped > 0 && node.audio.muted)
                node.audio.muted = false;
            return;
        }
        Quickshell.execDetached(["wpctl", "set-volume", "-l", String(maxVol), String(node.id), clamped.toFixed(2)]);
    }

    function adjustStreamVolume(node, deltaPercent) {
        if (!node)
            return;
        setStreamVolume(node, streamVolume(node) + (deltaPercent / 100.0));
    }

    function toggleStreamMute(node) {
        if (!node)
            return;
        if (Klang.ready) {
            Klang.setNodeMute(node.id, "toggle");
            return;
        }
        if (node.ready && node.audio) {
            node.audio.muted = !node.audio.muted;
            return;
        }
        Quickshell.execDetached(["wpctl", "set-mute", String(node.id), "toggle"]);
    }

    function moveStreamToSink(streamNode, sinkNode) {
        if (!streamNode || !sinkNode)
            return;
        const streamId = String(streamNode.id);
        if (!/^\d+$/.test(streamId))
            return;
        if (Klang.ready) {
            // Clear any legacy target.node override that could shadow target.object in WirePlumber
            Quickshell.execDetached(["pw-metadata", "-n", "default", "-d", streamId, "target.node"]);
            Klang.assignApp(streamNode.id, sinkNode.id);
            return;
        }
        const effectiveSink = routingTargetNode(sinkNode, false);
        const props = effectiveSink.properties || {};
        const target = props["object.serial"]
            ? String(props["object.serial"])
            : (effectiveSink.name ? String(effectiveSink.name) : String(effectiveSink.id));
        if (!target || target.startsWith("-"))
            return;
        Quickshell.execDetached([
            "sh", "-c",
            "pw-metadata -n default -d \"$1\" target.node >/dev/null 2>&1; pw-metadata -n default \"$1\" target.object \"$2\" >/dev/null 2>&1",
            "_",
            streamId,
            target
        ]);
    }

    function resetStreamSink(streamNode) {
        if (!streamNode)
            return;
        const streamId = String(streamNode.id);
        if (!/^\d+$/.test(streamId))
            return;
        Quickshell.execDetached([
            "sh", "-c",
            "pw-metadata -n default -d \"$1\" target.object >/dev/null 2>&1; pw-metadata -n default -d \"$1\" target.node >/dev/null 2>&1",
            "_",
            streamId
        ]);
        if (Klang.ready) {
            const defId = sink ? sink.id : -1;
            const cur = streamSink(streamNode);
            if (cur && defId >= 0 && cur.id !== defId)
                Klang.scheduleUnlinkStream(streamNode.id, defId, 120);
        }
    }

    function setDefaultSink(node) {
        if (!node)
            return;
        if (Klang.ready) {
            Klang.setDefault("sink", node.id);
            return;
        }
        Pipewire.preferredDefaultAudioSink = routingTargetNode(node, false);
    }

    function setDefaultSource(node) {
        if (!node)
            return;
        if (Klang.ready) {
            Klang.setDefault("source", node.id);
            return;
        }
        Pipewire.preferredDefaultAudioSource = routingTargetNode(node, true);
    }

    function toggleNodeFx(node) {
        if (!Klang.ready || !node)
            return false;
        return Klang.toggleDspBypass(node.id);
    }

    function toggleSinkFx() {
        return sink ? toggleNodeFx(sink) : false;
    }

    function toggleSourceFx() {
        return source ? toggleNodeFx(source) : false;
    }

    function _matchesPattern(candidate, pattern) {
        const c = String(candidate || "").toLowerCase();
        const p = String(pattern || "").trim().toLowerCase();
        if (!c || !p)
            return false;
        if (c === p)
            return true;
        if (p.indexOf("*") !== -1) {
            const escaped = p.replace(/[.+?^${}()|[\]\\]/g, "\\$&").replace(/\*/g, ".*");
            return new RegExp("^" + escaped + "$").test(c);
        }
        return false;
    }

    function _findSinkForPattern(pattern) {
        const list = sinks;
        for (let i = 0; i < list.length; i++) {
            const s = list[i];
            if (!s)
                continue;
            if (_matchesPattern(s.name, pattern) || _matchesPattern(displayName(s, ""), pattern))
                return s;
        }
        return null;
    }

    // Toggle default output between Config.audio.toggleSinks (or cycle all sinks if unconfigured)
    function toggleOutput() {
        const configured = Config.audio.toggleSinks || [];
        let pool = [];
        if (configured.length > 0) {
            const seen = {};
            for (let i = 0; i < configured.length; i++) {
                const matched = _findSinkForPattern(configured[i]);
                if (matched && !seen[matched.id]) {
                    seen[matched.id] = true;
                    pool.push(matched);
                }
            }
        }
        if (pool.length < 2)
            pool = sinks;
        if (pool.length < 2)
            return false;

        let curIdx = -1;
        if (sink) {
            for (let j = 0; j < pool.length; j++) {
                if (pool[j] && pool[j].id === sink.id) {
                    curIdx = j;
                    break;
                }
            }
        }
        const nextSink = pool[(curIdx + 1) % pool.length];
        if (!nextSink)
            return false;
        setDefaultSink(nextSink);
        lastOsdKind = "sink";
        osdTriggered("sink");
        return true;
    }

    function _checkSinkChange() {
        if (!sink || !sink.ready || !sink.audio || isNaN(sink.audio.volume))
            return;
        const id = sink.id;
        const vol = sink.audio.volume;
        const muted = sink.audio.muted;
        if (!_sinkBaselineReady || id !== _lastSinkId) {
            _sinkBaselineReady = true;
            _lastSinkId = id;
            _lastSinkVol = vol;
            _lastSinkMuted = muted;
            return;
        }
        if (Math.abs(vol - _lastSinkVol) > 0.004 || muted !== _lastSinkMuted) {
            _lastSinkVol = vol;
            _lastSinkMuted = muted;
            lastOsdKind = "sink";
            osdTriggered("sink");
        }
    }

    function _checkSourceChange() {
        if (!source || !source.ready || !source.audio || isNaN(source.audio.volume))
            return;
        const id = source.id;
        const vol = source.audio.volume;
        const muted = sourceMuted;
        if (!_sourceBaselineReady || id !== _lastSourceId) {
            _sourceBaselineReady = true;
            _lastSourceId = id;
            _lastSourceVol = vol;
            _lastSourceMuted = muted;
            return;
        }
        if (Math.abs(vol - _lastSourceVol) > 0.004 || muted !== _lastSourceMuted) {
            _lastSourceVol = vol;
            _lastSourceMuted = muted;
            lastOsdKind = "source";
            osdTriggered("source");
        }
    }

    onSinkChanged: _checkSinkChange()
    onSourceChanged: _checkSourceChange()

    Connections {
        target: root.sink
        ignoreUnknownSignals: true
        function onReadyChanged() { root._checkSinkChange(); }
    }

    Connections {
        target: root.sink ? root.sink.audio : null
        ignoreUnknownSignals: true
        function onVolumesChanged() { root._checkSinkChange(); }
        function onMutedChanged() { root._checkSinkChange(); }
    }

    Connections {
        target: root.source
        ignoreUnknownSignals: true
        function onReadyChanged() { root._checkSourceChange(); }
    }

    Connections {
        target: root.source ? root.source.audio : null
        ignoreUnknownSignals: true
        function onVolumesChanged() { root._checkSourceChange(); }
        function onMutedChanged() { root._checkSourceChange(); }
    }

    Connections {
        target: (root._rawDefaultSource && root._rawDefaultSource !== root.source) ? root._rawDefaultSource.audio : null
        ignoreUnknownSignals: true
        function onMutedChanged() { root._checkSourceChange(); }
    }
}
