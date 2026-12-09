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
