pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.config
import "PipewireUtils.js" as PwUtils

Singleton {
    id: root

    // Direct /dev/video* and non-PipeWire recorder/remote-desktop results from /proc scan
    property var procCameraApps: []
    property var procScreenApps: []
    property var procRemoteApps: []

    // Debounce state for transient V4L2 /dev/video* device-enumeration probes
    property var _pendingProcCameraApps: []
    property bool _scanIsConfirm: false
    property bool _cameraConfirmPending: false

    // Device usage history (newest first): [{ id, kind, app, startedAt, endedAt, active }]
    property var history: []
    property int historyTimeRev: 0
    readonly property int historyCount: history.length

    readonly property int _coalesceWindowMs: 5000
    property var _activeSessionIds: ({})
    property int _historySeq: 0
    property bool _historyLoaded: false
    property bool _stateDirReady: false
    property bool _pendingHistorySave: false

    readonly property string stateDir: {
        const override = Quickshell.env("BOWERBIRD_STATE_DIR");
        if (override && override.length > 0)
            return override;
        const xdg = Quickshell.env("XDG_STATE_HOME");
        if (xdg && xdg.length > 0)
            return xdg + "/bowerbird";
        const home = Quickshell.env("HOME");
        return (home && home.length > 0 ? home : "/tmp") + "/.local/state/bowerbird";
    }

    readonly property string historyPath: stateDir + "/privacy-history.json"

    PwObjectTracker {
        id: allNodesTracker
        objects: Pipewire.nodes.values
    }

    PwObjectTracker {
        id: allLinksTracker
        objects: Pipewire.links.values
    }

    PwObjectTracker {
        id: defaultSourceTracker
        objects: Pipewire.defaultAudioSource ? [Pipewire.defaultAudioSource] : []
    }

    function cleanBinaryName(raw) {
        return PwUtils.cleanBinaryName(raw);
    }

    function appLabelForNode(node) {
        if (!node)
            return "Unknown";
        const props = node.properties || {};
        const appName = props["application.name"] || "";
        const bin = cleanBinaryName(props["application.process.binary"] || "");
        const generic = /^(webrtc\b|chromium|chrome|electron|pipewire|alsa|pulseaudio)/i;

        if (appName && !generic.test(appName))
            return appName;
        if (bin)
            return bin;
        if (appName)
            return appName;
        return node.nickname || node.description || node.name || "Unknown";
    }

    function isIgnoredAudioConsumer(node) {
        return PwUtils.isIgnoredAudioNode(node);
    }

    function isCameraSource(node) {
        if (!node)
            return false;
        const props = node.properties || {};
        const mediaClass = String(props["media.class"] || "");
        const role = String(props["media.role"] || "").toLowerCase();
        const name = String(node.name || "").toLowerCase();
        const api = String(props["device.api"] || "").toLowerCase();

        if (role === "camera")
            return true;
        if (api === "v4l2" || api === "libcamera")
            return mediaClass === "Video/Source" || (node.type & PwNodeType.VideoSource) === PwNodeType.VideoSource;
        return name.startsWith("v4l2_input.") || name.startsWith("libcamera_input.");
    }

    function isScreenSource(node) {
        if (!node || isCameraSource(node))
            return false;
        const props = node.properties || {};
        const mediaClass = String(props["media.class"] || "");
        const isVideoSrc = mediaClass === "Video/Source" || (node.type & PwNodeType.VideoSource) === PwNodeType.VideoSource;
        if (!isVideoSrc)
            return false;

        const name = String(node.name || "").toLowerCase();
        const app = String(props["application.name"] || "").toLowerCase();
        const mediaName = String(props["media.name"] || "").toLowerCase();
        return name.startsWith("xdph")
            || app.includes("xdg-desktop-portal")
            || app.includes("hyprland")
            || mediaName.includes("screen")
            || mediaName.includes("xdph")
            || mediaName.includes("monitor")
            || mediaName.includes("window")
            || mediaName.includes("cast");
    }

    function pushUnique(arr, label) {
        const clean = String(label || "").trim();
        if (!clean)
            return;
        if (arr.indexOf(clean) === -1)
            arr.push(clean);
    }

    function extractMonitorsFromNode(node, out) {
        if (!node)
            return;
        const props = node.properties || {};
        const haystack = [
            node.name || "",
            node.description || "",
            node.nickname || "",
            props["media.name"] || "",
            props["node.description"] || "",
            props["node.nick"] || ""
        ].join(" ");
        if (!haystack.trim())
            return;

        const mons = Hyprland.monitors.values;
        for (let i = 0; i < mons.length; i++) {
            const m = mons[i];
            if (!m || !m.name)
                continue;
            const escaped = String(m.name).replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
            const re = new RegExp("(^|[^A-Za-z0-9_-])" + escaped + "($|[^A-Za-z0-9_-])");
            if (re.test(haystack))
                pushUnique(out, m.name);
        }
    }

    // Event-driven PipeWire graph classification
    readonly property var pwState: {
        const mic = [];
        const audioCap = [];
        const screen = [];
        const cam = [];
        const streamMons = [];
        let micSourcesCount = 0;
        let micSourcesMuted = 0;

        if (!Pipewire.ready) {
            return {
                micApps: mic,
                audioCaptureApps: audioCap,
                screenApps: screen,
                cameraApps: cam,
                streamMonitors: streamMons,
                allActiveSourcesMuted: false
            };
        }

        const links = Pipewire.links.values;
        const nodes = Pipewire.nodes.values;
        const nodesByName = {};
        for (let k = 0; k < nodes.length; k++) {
            const nd = nodes[k];
            if (nd && nd.name)
                nodesByName[nd.name] = nd;
        }
        const seenMicSources = {};

        for (let i = 0; i < links.length; i++) {
            const lnk = links[i];
            if (!lnk || lnk.state !== PwLinkState.Active)
                continue;

            const src = lnk.source;
            const dst = lnk.target;
            if (!src || !dst)
                continue;

            // Touch ready/properties so QML tracks reactive updates
            const srcReady = src.ready;
            const dstReady = dst.ready;
            const srcProps = src.properties || {};
            const dstProps = dst.properties || {};
            const srcClass = String(srcProps["media.class"] || "");
            const dstClass = String(dstProps["media.class"] || "");

            // 1. Audio capture streams
            const isAudioInput = dstClass === "Stream/Input/Audio" || dst.type === PwNodeType.AudioInStream;
            if (isAudioInput && !isIgnoredAudioConsumer(dst)) {
                const captureSink = String(dstProps["stream.capture.sink"] || "") === "true";
                const srcIsSinkOrPlayback = srcClass === "Audio/Sink"
                    || srcClass === "Stream/Output/Audio"
                    || src.isSink;
                const srcIsAudioSource = srcClass.startsWith("Audio/Source")
                    || (src.type & PwNodeType.AudioSource) === PwNodeType.AudioSource;

                if (captureSink || srcIsSinkOrPlayback) {
                    pushUnique(audioCap, appLabelForNode(dst));
                } else if (srcIsAudioSource || (srcReady && !srcIsSinkOrPlayback)) {
                    pushUnique(mic, appLabelForNode(dst));
                    if (!seenMicSources[src.id]) {
                        seenMicSources[src.id] = true;
                        micSourcesCount++;
                        let isMuted = !!(src.audio && src.audio.muted);
                        if (!isMuted && PwUtils.isKlangDeviceFxInsert(src)) {
                            const hwName = PwUtils.klangDeviceFxTargetName(src);
                            const hwNode = hwName ? nodesByName[hwName] : null;
                            if (hwNode && hwNode.audio && hwNode.audio.muted)
                                isMuted = true;
                        }
                        if (isMuted)
                            micSourcesMuted++;
                    }
                }
            }

            // 2. Video capture streams (camera vs screen share)
            if (isCameraSource(src)) {
                pushUnique(cam, appLabelForNode(dst));
            } else if (isScreenSource(src)) {
                pushUnique(screen, appLabelForNode(dst));
                extractMonitorsFromNode(src, streamMons);
            } else if (dstClass === "Stream/Input/Video") {
                pushUnique(screen, appLabelForNode(dst));
                extractMonitorsFromNode(src, streamMons);
            }
        }

        // Also detect active xdg-desktop-portal-hyprland screencast nodes even before/without linkGroup
        for (let j = 0; j < nodes.length; j++) {
            const n = nodes[j];
            if (!n || !n.ready)
                continue;
            const props = n.properties || {};
            const app = String(props["application.name"] || "").toLowerCase();
            const nName = String(n.name || "").toLowerCase();
            const mClass = String(props["media.class"] || "");
            if (mClass === "Video/Source" && !isCameraSource(n)
                && (nName.startsWith("xdph") || app.includes("xdg-desktop-portal"))) {
                if (screen.length === 0)
                    pushUnique(screen, "Screen Share");
                extractMonitorsFromNode(n, streamMons);
            }
        }

        const defaultMuted = Audio.sourceMuted;
        const allMuted = micSourcesCount > 0 ? (micSourcesMuted === micSourcesCount) : defaultMuted;

        return {
            micApps: mic,
            audioCaptureApps: audioCap,
            screenApps: screen,
            cameraApps: cam,
            streamMonitors: streamMons,
            allActiveSourcesMuted: allMuted
        };
    }

    function mergeUnique(a, b) {
        const out = [];
        for (let i = 0; i < a.length; i++)
            pushUnique(out, a[i]);
        for (let j = 0; j < b.length; j++)
            pushUnique(out, b[j]);
        return out;
    }

    readonly property var micApps: pwState.micApps
    readonly property var audioCaptureApps: pwState.audioCaptureApps
    readonly property var screenApps: mergeUnique(pwState.screenApps, procScreenApps)
    readonly property var cameraApps: mergeUnique(pwState.cameraApps, procCameraApps)
    readonly property var remoteDesktopApps: procRemoteApps
    readonly property var detectedStreamMonitors: pwState.streamMonitors

    readonly property bool micActive: Config.privacy.showMic && micApps.length > 0
    readonly property bool micMuted: pwState.allActiveSourcesMuted
    readonly property bool screenActive: Config.privacy.showScreen && screenApps.length > 0
    readonly property bool cameraActive: Config.privacy.showCamera && cameraApps.length > 0
    readonly property bool audioCaptureActive: Config.privacy.showAudioCapture && audioCaptureApps.length > 0
    readonly property bool remoteDesktopActive: Config.privacy.showRemoteDesktop && remoteDesktopApps.length > 0

    readonly property bool anyActive: Config.privacy.enabled && (
        cameraActive || screenActive || remoteDesktopActive || micActive || audioCaptureActive
    )

    // True when a live sensor (camera, screen, remote desktop, or unmuted mic) is active
    readonly property bool criticalActive: cameraActive || screenActive || remoteDesktopActive || (micActive && !micMuted)

    onCameraAppsChanged: historySyncTimer.restart()
    onScreenAppsChanged: historySyncTimer.restart()
    onRemoteDesktopAppsChanged: historySyncTimer.restart()
    onMicAppsChanged: historySyncTimer.restart()
    onAudioCaptureAppsChanged: historySyncTimer.restart()

    function toggleMicMute() {
        Audio.toggleSourceMute();
    }

    function _maxHistory() {
        return Math.max(10, Config.privacy.maxHistory);
    }

    function _syncHistory() {
        if (!Config.privacy.enabled || !Config.privacy.showHistory)
            return;

        const now = Date.now();
        const currentByKey = {};
        const groups = [
            { kind: "camera", apps: cameraActive ? cameraApps : [] },
            { kind: "screen", apps: screenActive ? screenApps : [] },
            { kind: "remote", apps: remoteDesktopActive ? remoteDesktopApps : [] },
            { kind: "mic", apps: micActive ? micApps : [] },
            { kind: "audio", apps: audioCaptureActive ? audioCaptureApps : [] }
        ];

        for (let g = 0; g < groups.length; g++) {
            const grp = groups[g];
            const list = grp.apps || [];
            for (let i = 0; i < list.length; i++) {
                const app = String(list[i] || "").trim();
                if (!app)
                    continue;
                const key = grp.kind + "\x00" + app;
                currentByKey[key] = { kind: grp.kind, app: app };
            }
        }

        const nextHistory = history.slice();
        const nextActive = {};
        const prevKeys = Object.keys(_activeSessionIds);
        let changed = false;

        // End sessions that are no longer active
        for (let i = 0; i < prevKeys.length; i++) {
            const key = prevKeys[i];
            const sid = _activeSessionIds[key];
            if (currentByKey[key]) {
                nextActive[key] = sid;
                continue;
            }
            for (let j = 0; j < nextHistory.length; j++) {
                const e = nextHistory[j];
                if (e && e.id === sid && e.active) {
                    nextHistory[j] = {
                        id: e.id,
                        kind: e.kind,
                        app: e.app,
                        startedAt: e.startedAt,
                        endedAt: now,
                        active: false
                    };
                    changed = true;
                    break;
                }
            }
        }

        // Start (or coalesce) newly active sessions
        const curKeys = Object.keys(currentByKey);
        for (let i = 0; i < curKeys.length; i++) {
            const key = curKeys[i];
            if (nextActive[key])
                continue;

            const info = currentByKey[key];
            let reusedIndex = -1;
            for (let j = 0; j < nextHistory.length; j++) {
                const e = nextHistory[j];
                if (!e || e.kind !== info.kind || e.app !== info.app)
                    continue;
                if (!e.active && e.endedAt > 0 && (now - e.endedAt) <= _coalesceWindowMs)
                    reusedIndex = j;
                break;
            }

            if (reusedIndex >= 0) {
                const prev = nextHistory[reusedIndex];
                const reopened = {
                    id: prev.id,
                    kind: prev.kind,
                    app: prev.app,
                    startedAt: prev.startedAt,
                    endedAt: 0,
                    active: true
                };
                nextHistory.splice(reusedIndex, 1);
                nextHistory.unshift(reopened);
                nextActive[key] = reopened.id;
                changed = true;
            } else {
                _historySeq++;
                const entry = {
                    id: String(now) + "-" + String(_historySeq),
                    kind: info.kind,
                    app: info.app,
                    startedAt: now,
                    endedAt: 0,
                    active: true
                };
                nextHistory.unshift(entry);
                nextActive[key] = entry.id;
                changed = true;
            }
        }

        const cap = _maxHistory();
        if (nextHistory.length > cap) {
            for (let idx = nextHistory.length - 1; idx >= 0 && nextHistory.length > cap; idx--) {
                if (!nextHistory[idx].active) {
                    nextHistory.splice(idx, 1);
                    changed = true;
                }
            }
            if (nextHistory.length > cap) {
                nextHistory.length = cap;
                changed = true;
            }
        }

        _activeSessionIds = nextActive;
        if (changed) {
            history = nextHistory;
            _scheduleHistorySave();
        }
    }

    function clearHistory() {
        if (history.length === 0)
            return;
        history = [];
        _scheduleHistorySave();
    }

    function historyForKind(kind) {
        if (!kind || kind === "all")
            return history;
        const out = [];
        for (let i = 0; i < history.length; i++) {
            if (history[i] && history[i].kind === kind)
                out.push(history[i]);
        }
        return out;
    }

    function formatClockTime(tsMs, nowMs) {
        if (!tsMs || tsMs <= 0)
            return "";
        const d = new Date(tsMs);
        const now = new Date(nowMs !== undefined ? nowMs : Date.now());
        const sameDay = d.getFullYear() === now.getFullYear()
            && d.getMonth() === now.getMonth()
            && d.getDate() === now.getDate();
        return Qt.formatDateTime(d, sameDay ? "HH:mm:ss" : "dd MMM HH:mm");
    }

    function formatRelativeTime(tsMs, nowMs) {
        if (!tsMs || tsMs <= 0)
            return "";
        const now = nowMs !== undefined ? nowMs : Date.now();
        const diffSec = Math.max(0, Math.floor((now - tsMs) / 1000));
        if (diffSec < 10)
            return "just now";
        if (diffSec < 60)
            return diffSec + "s ago";
        const diffMin = Math.floor(diffSec / 60);
        if (diffMin < 60)
            return diffMin + "m ago";
        const diffHr = Math.floor(diffMin / 60);
        if (diffHr < 24)
            return diffHr + "h ago";
        const diffDay = Math.floor(diffHr / 24);
        return diffDay + "d ago";
    }

    function formatDuration(startedAt, endedAt, active, nowMs) {
        if (!startedAt || startedAt <= 0)
            return "";
        const end = active ? (nowMs !== undefined ? nowMs : Date.now()) : endedAt;
        if (!end || end < startedAt)
            return "<1s";
        const totalSec = Math.floor((end - startedAt) / 1000);
        if (totalSec < 1)
            return "<1s";
        if (totalSec < 60)
            return totalSec + "s";
        const mins = Math.floor(totalSec / 60);
        const secs = totalSec % 60;
        if (mins < 60)
            return secs > 0 ? (mins + "m " + secs + "s") : (mins + "m");
        const hrs = Math.floor(mins / 60);
        const remMins = mins % 60;
        return remMins > 0 ? (hrs + "h " + remMins + "m") : (hrs + "h");
    }

    function historyJson() {
        return JSON.stringify(history);
    }

    function _loadHistoryFromText(txt) {
        _historyLoaded = true;
        if (!Config.privacy.persistHistory || !txt || txt.trim() === "")
            return;
        try {
            const parsed = JSON.parse(txt);
            const rawList = (parsed && Array.isArray(parsed.entries)) ? parsed.entries : [];
            const validKinds = { camera: true, screen: true, remote: true, mic: true, audio: true };
            const cap = _maxHistory();
            const clean = [];
            for (let i = 0; i < rawList.length && clean.length < cap; i++) {
                const item = rawList[i];
                if (!item || typeof item !== "object")
                    continue;
                const kind = String(item.kind || "");
                const app = String(item.app || "").trim();
                const startedAt = Number(item.startedAt || 0);
                if (!validKinds[kind] || !app || !isFinite(startedAt) || startedAt <= 0)
                    continue;
                const rawEnded = Number(item.endedAt || 0);
                const endedAt = (isFinite(rawEnded) && rawEnded >= startedAt) ? rawEnded : startedAt;
                _historySeq++;
                clean.push({
                    id: String(item.id || (String(startedAt) + "-" + String(_historySeq))),
                    kind: kind,
                    app: app,
                    startedAt: startedAt,
                    endedAt: endedAt,
                    active: false
                });
            }
            if (clean.length > 0)
                history = clean;
        } catch (e) {
            // Ignore malformed state file
        }
    }

    function _scheduleHistorySave() {
        if (!Config.privacy.persistHistory)
            return;
        historySaveTimer.restart();
    }

    function _writeHistoryNow() {
        if (!Config.privacy.persistHistory)
            return;
        if (!_stateDirReady) {
            _pendingHistorySave = true;
            if (!stateDirMaker.running)
                stateDirMaker.running = true;
            return;
        }
        _pendingHistorySave = false;
        const now = Date.now();
        const serializable = [];
        for (let i = 0; i < history.length; i++) {
            const e = history[i];
            if (!e)
                continue;
            serializable.push({
                id: e.id,
                kind: e.kind,
                app: e.app,
                startedAt: e.startedAt,
                endedAt: e.active ? now : e.endedAt,
                active: false
            });
        }
        historyFile.setText(JSON.stringify({ version: 1, entries: serializable }));
    }

    // Lightweight ~20ms scan for direct V4L2 /dev/video* users, non-PipeWire
    // Wayland screen recorders, and remote desktop daemons.
    readonly property string procScanScript:
        "for p in /proc/[0-9]*/comm; do " +
            "[ -r \"$p\" ] || continue; " +
            "read -r comm < \"$p\" 2>/dev/null || continue; " +
            "case \"$comm\" in " +
                "wf-recorder|wl-screenrec|gpu-screen-reco*|gsr-kms-server) printf 'screen\\t%s\\n' \"$comm\" ;; " +
                "wayvnc|rustdesk|sunshine|x11vnc) printf 'remote\\t%s\\n' \"$comm\" ;; " +
            "esac; " +
        "done; " +
        "has_video=0; " +
        "for v in /dev/video[0-9]*; do [ -e \"$v\" ] && has_video=1 && break; done; " +
        "if [ \"$has_video\" -eq 1 ]; then " +
            "find /proc/[0-9]*/fd -maxdepth 1 -lname '/dev/video[0-9]*' 2>/dev/null | while IFS= read -r fd; do " +
                "pid=\"${fd#/proc/}\"; pid=\"${pid%%/*}\"; " +
                "read -r comm < \"/proc/$pid/comm\" 2>/dev/null || continue; " +
                "exe=$(readlink \"/proc/$pid/exe\" 2>/dev/null || true); " +
                "exe_base=\"${exe##*/}\"; " +
                "case \"$comm\" in " +
                    "pipewire|wireplumber|.xdg-desktop-po*|xdg-desktop-por*) continue ;; " +
                "esac; " +
                "case \"$exe_base\" in " +
                    "pipewire|wireplumber|.xdg-desktop-po*|xdg-desktop-por*) continue ;; " +
                "esac; " +
                "target=$(readlink \"$fd\" 2>/dev/null || true); " +
                "vdev=\"${target##*/}\"; " +
                "streaming=0; " +
                "if [ -n \"$vdev\" ] && [ -d \"/sys/class/video4linux/$vdev/device\" ]; then " +
                    "for iface in /sys/class/video4linux/\"$vdev\"/device/../*:*; do " +
                        "[ -r \"$iface/bInterfaceClass\" ] || continue; " +
                        "read -r cls < \"$iface/bInterfaceClass\" 2>/dev/null || continue; " +
                        "read -r sub < \"$iface/bInterfaceSubClass\" 2>/dev/null || continue; " +
                        "if [ \"$cls\" = \"0e\" ] && [ \"$sub\" = \"02\" ]; then " +
                            "read -r alt < \"$iface/bAlternateSetting\" 2>/dev/null || alt=0; " +
                            "if [ \"${alt:-0}\" -gt 0 ] 2>/dev/null; then " +
                                "streaming=1; " +
                                "break; " +
                            "fi; " +
                        "fi; " +
                    "done; " +
                "fi; " +
                "if [ \"$streaming\" -eq 1 ]; then " +
                    "printf 'camera_live\\t%s\\n' \"${exe:-$comm}\"; " +
                "else " +
                    "printf 'camera\\t%s\\n' \"${exe:-$comm}\"; " +
                "fi; " +
            "done; " +
        "fi"

    function _applyCameraScanResult(cam, camLive) {
        const debounceMs = Math.max(0, Config.privacy.cameraProbeDebounceMs);
        const isConfirm = root._scanIsConfirm;
        root._scanIsConfirm = false;

        if (debounceMs === 0) {
            root.procCameraApps = mergeUnique(camLive, cam);
            root._pendingProcCameraApps = [];
            cameraConfirmTimer.stop();
            return;
        }

        const confirmed = [];
        const unconfirmed = [];

        // USB UVC devices with active VideoStreaming altsetting (>0) are streaming frames right now
        for (let i = 0; i < camLive.length; i++)
            pushUnique(confirmed, camLive[i]);

        for (let i = 0; i < cam.length; i++) {
            const app = cam[i];
            if (confirmed.indexOf(app) !== -1)
                continue;
            const alreadyActive = root.procCameraApps.indexOf(app) !== -1;
            const wasPending = isConfirm && root._pendingProcCameraApps.indexOf(app) !== -1;
            if (alreadyActive || wasPending)
                pushUnique(confirmed, app);
            else
                pushUnique(unconfirmed, app);
        }

        root.procCameraApps = confirmed;

        if (unconfirmed.length > 0) {
            if (!isConfirm && cameraConfirmTimer.running) {
                root._pendingProcCameraApps = mergeUnique(root._pendingProcCameraApps, unconfirmed);
            } else {
                root._pendingProcCameraApps = unconfirmed;
                cameraConfirmTimer.interval = debounceMs;
                cameraConfirmTimer.restart();
            }
        } else {
            root._pendingProcCameraApps = [];
            cameraConfirmTimer.stop();
        }
    }

    Process {
        id: deviceScanProc
        command: ["sh", "-c", root.procScanScript]
        stdout: StdioCollector {
            onStreamFinished: {
                const cam = [];
                const camLive = [];
                const scr = [];
                const rem = [];
                const lines = text.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim();
                    if (!line)
                        continue;
                    const tab = line.indexOf("\t");
                    if (tab < 0)
                        continue;
                    const kind = line.slice(0, tab);
                    const name = root.cleanBinaryName(line.slice(tab + 1));
                    if (kind === "camera_live")
                        root.pushUnique(camLive, name);
                    else if (kind === "camera")
                        root.pushUnique(cam, name);
                    else if (kind === "screen")
                        root.pushUnique(scr, name);
                    else if (kind === "remote")
                        root.pushUnique(rem, name);
                }
                root._applyCameraScanResult(cam, camLive);
                root.procScreenApps = scr;
                root.procRemoteApps = rem;

                if (root._cameraConfirmPending) {
                    root._cameraConfirmPending = false;
                    root._scanIsConfirm = true;
                    deviceScanProc.running = true;
                }
            }
        }
    }

    Timer {
        id: cameraConfirmTimer
        interval: Math.max(50, Config.privacy.cameraProbeDebounceMs)
        repeat: false
        onTriggered: {
            if (root._pendingProcCameraApps.length === 0)
                return;
            if (deviceScanProc.running) {
                root._cameraConfirmPending = true;
            } else {
                root._scanIsConfirm = true;
                deviceScanProc.running = true;
            }
        }
    }

    Timer {
        interval: Math.max(1000, Config.privacy.devicePollIntervalMs)
        running: Config.privacy.enabled && (Config.privacy.showCamera || Config.privacy.showScreen || Config.privacy.showRemoteDesktop)
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!deviceScanProc.running) {
                root._scanIsConfirm = false;
                deviceScanProc.running = true;
            }
        }
    }

    Timer {
        id: historySyncTimer
        interval: 50
        repeat: false
        onTriggered: root._syncHistory()
    }

    Timer {
        id: historySaveTimer
        interval: 400
        repeat: false
        onTriggered: root._writeHistoryNow()
    }

    // Refresh relative timestamps & live durations while sidebar is open
    Timer {
        interval: 15000
        running: ShellState.notificationsOpen && root.history.length > 0
        repeat: true
        onTriggered: root.historyTimeRev++
    }

    Process {
        id: stateDirMaker
        command: ["mkdir", "-p", root.stateDir]
        running: false
        onExited: exitCode => {
            if (exitCode === 0) {
                root._stateDirReady = true;
                if (root._pendingHistorySave)
                    root._writeHistoryNow();
            }
        }
    }

    FileView {
        id: historyFile
        path: root.historyPath
        blockLoading: true
        printErrors: false
        onLoaded: {
            if (!root._historyLoaded)
                root._loadHistoryFromText(text());
        }
    }

    Component.onCompleted: {
        if (!_historyLoaded)
            _loadHistoryFromText(historyFile.text());
        stateDirMaker.running = true;
        historySyncTimer.restart();
    }

    Component.onDestruction: {
        if (historySaveTimer.running || Object.keys(_activeSessionIds).length > 0)
            _writeHistoryNow();
    }
}
