pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.config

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
            if (Pipewire.defaultAudioSink)
                list.push(Pipewire.defaultAudioSink);
            if (Pipewire.defaultAudioSource)
                list.push(Pipewire.defaultAudioSource);
            return list;
        }
    }

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource

    readonly property real maxVol: Math.max(0.1, Config.audio.maxVolume)

    readonly property real sinkVolume: (sink && sink.ready && sink.audio && !isNaN(sink.audio.volume))
        ? Math.max(0, sink.audio.volume)
        : 0
    readonly property int sinkPercent: Math.round(sinkVolume * 100)
    readonly property bool sinkMuted: !!(sink && sink.ready && sink.audio && sink.audio.muted)
    readonly property string sinkName: displayName(sink, "Output")

    readonly property real sourceVolume: (source && source.ready && source.audio && !isNaN(source.audio.volume))
        ? Math.max(0, source.audio.volume)
        : 0
    readonly property int sourcePercent: Math.round(sourceVolume * 100)
    readonly property bool sourceMuted: !!(source && source.ready && source.audio && source.audio.muted)
    readonly property string sourceName: displayName(source, "Microphone")

    function displayName(node, fallback) {
        if (!node)
            return fallback;
        const props = node.properties || {};
        return node.description || node.nickname || props["node.description"] || node.name || fallback;
    }

    function cleanBinaryName(raw) {
        if (!raw)
            return "";
        return String(raw)
            .replace(/^.*\//, "")
            .replace(/^\./, "")
            .replace(/-wrapped$/, "");
    }

    function isVirtualFilterDevice(node) {
        if (!node)
            return true;
        const name = String(node.name || "").toLowerCase();
        const props = node.properties || {};
        const appId = String(props["application.id"] || "").toLowerCase();
        if (name.startsWith("easyeffects_") || name.startsWith("ee_"))
            return true;
        if (appId === "com.github.wwmm.easyeffects")
            return true;
        return false;
    }

    function isIgnoredPlaybackStream(node) {
        if (!node)
            return true;
        if (isVirtualFilterDevice(node))
            return true;
        const props = node.properties || {};
        const role = String(props["media.role"] || "").toLowerCase();
        if (role === "dsp")
            return true;
        if (String(props["stream.monitor"] || "") === "true")
            return true;

        const name = String(node.name || "").toLowerCase();
        if (name.startsWith("ee_") || name.startsWith("easyeffects") || name === "cava")
            return true;

        const appId = String(props["application.id"] || "").toLowerCase();
        const appName = String(props["application.name"] || "").toLowerCase();
        const bin = cleanBinaryName(props["application.process.binary"] || "").toLowerCase();
        const ignored = [
            "com.github.wwmm.easyeffects",
            "easyeffects",
            "easy effects",
            "pavucontrol",
            "pwvucontrol",
            "qpwgraph",
            "helvum",
            "wireplumber",
            "quickshell",
            "cava",
            "jamesdsp",
            "noisetorch"
        ];
        for (let i = 0; i < ignored.length; i++) {
            const ig = ignored[i];
            if (appId === ig || appName === ig || bin === ig)
                return true;
        }
        return false;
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

    readonly property var sinks: {
        if (!Pipewire.ready)
            return [];
        const nodes = Pipewire.nodes.values;
        const out = [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (!n || !n.ready || n.isStream)
                continue;
            const props = n.properties || {};
            const mc = String(props["media.class"] || "");
            if (mc !== "Audio/Sink" && n.type !== PwNodeType.AudioSink)
                continue;
            if (isVirtualFilterDevice(n) && (!sink || n.id !== sink.id))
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
        const out = [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (!n || !n.ready || n.isStream)
                continue;
            const props = n.properties || {};
            const mc = String(props["media.class"] || "");
            if (mc !== "Audio/Source" && n.type !== PwNodeType.AudioSource)
                continue;
            if (isVirtualFilterDevice(n) && (!source || n.id !== source.id))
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

        const links = Pipewire.links.values;
        let filterRealSink = root.sink;

        // First pass: see if a virtual filter (like EasyEffects) outputs to a specific real sink
        for (let i = 0; i < links.length; i++) {
            const lnk = links[i];
            if (!lnk || !lnk.source || !lnk.target)
                continue;
            const _st = lnk.state;
            const src = lnk.source;
            const dst = lnk.target;
            if (!src.ready || !dst.ready)
                continue;
            if (!isVirtualFilterDevice(src))
                continue;
            const dstProps = dst.properties || {};
            const dstClass = String(dstProps["media.class"] || "");
            const dstIsSink = dstClass === "Audio/Sink" || dst.type === PwNodeType.AudioSink;
            if (dstIsSink && !isVirtualFilterDevice(dst)) {
                filterRealSink = dst;
                if (_st === PwLinkState.Active)
                    break;
            }
        }

        // Second pass: resolve each playback stream's linked sink (preferring Active links)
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

            const resolvedDst = (isVirtualFilterDevice(dst) && (!root.sink || dst.id !== root.sink.id))
                ? filterRealSink
                : dst;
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
        if (sink && sink.ready && sink.audio) {
            sink.audio.muted = !sink.audio.muted;
            return;
        }
        Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
    }

    function setSourceVolume(v) {
        const clamped = clampVolume(v);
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
        if (source && source.ready && source.audio) {
            source.audio.muted = !source.audio.muted;
            return;
        }
        Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"]);
    }

    function setStreamVolume(node, v) {
        if (!node)
            return;
        const clamped = clampVolume(v);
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
        if (node.ready && node.audio) {
            node.audio.muted = !node.audio.muted;
            return;
        }
        Quickshell.execDetached(["wpctl", "set-mute", String(node.id), "toggle"]);
    }

    function moveStreamToSink(streamNode, sinkNode) {
        if (!streamNode || !sinkNode)
            return;
        const props = sinkNode.properties || {};
        const target = props["object.serial"]
            ? String(props["object.serial"])
            : (sinkNode.name ? String(sinkNode.name) : String(sinkNode.id));
        Quickshell.execDetached([
            "sh", "-c",
            "pw-metadata -n default -d \"$1\" target.node >/dev/null 2>&1; pw-metadata -n default \"$1\" target.object \"$2\" >/dev/null 2>&1",
            "_",
            String(streamNode.id),
            target
        ]);
    }

    function resetStreamSink(streamNode) {
        if (!streamNode)
            return;
        Quickshell.execDetached([
            "sh", "-c",
            "pw-metadata -n default -d \"$1\" target.object >/dev/null 2>&1; pw-metadata -n default -d \"$1\" target.node >/dev/null 2>&1",
            "_",
            String(streamNode.id)
        ]);
    }

    function setDefaultSink(node) {
        if (!node)
            return;
        Pipewire.preferredDefaultAudioSink = node;
    }

    function setDefaultSource(node) {
        if (!node)
            return;
        Pipewire.preferredDefaultAudioSource = node;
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
        const muted = source.audio.muted;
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
}
