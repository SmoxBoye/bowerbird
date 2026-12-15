pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.config

Singleton {
    id: root

    // Direct /dev/video* and non-PipeWire recorder/remote-desktop results from /proc scan
    property var procCameraApps: []
    property var procScreenApps: []
    property var procRemoteApps: []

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
        if (!raw)
            return "";
        return String(raw)
            .replace(/^.*\//, "")
            .replace(/^\./, "")
            .replace(/-wrapped$/, "");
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
        if (!node)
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
            || mediaName.includes("cast")
            || isVideoSrc;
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
            if (haystack.indexOf(m.name) !== -1)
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
                        if (src.audio && src.audio.muted)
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
        const nodes = Pipewire.nodes.values;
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

        const defaultMuted = !!(Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio && Pipewire.defaultAudioSource.audio.muted);
        const allMuted = micSourcesCount > 0 ? (micSourcesMuted === micSourcesCount || defaultMuted) : defaultMuted;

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

    function toggleMicMute() {
        const src = Pipewire.defaultAudioSource;
        if (src && src.ready && src.audio) {
            src.audio.muted = !src.audio.muted;
            return;
        }
        Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"]);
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
                "case \"$comm\" in " +
                    "pipewire|wireplumber|.xdg-desktop-po*|xdg-desktop-por*) continue ;; " +
                    "*) printf 'camera\\t%s\\n' \"$comm\" ;; " +
                "esac; " +
            "done; " +
        "fi"

    Process {
        id: deviceScanProc
        command: ["sh", "-c", root.procScanScript]
        stdout: StdioCollector {
            onStreamFinished: {
                const cam = [];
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
                    if (kind === "camera")
                        root.pushUnique(cam, name);
                    else if (kind === "screen")
                        root.pushUnique(scr, name);
                    else if (kind === "remote")
                        root.pushUnique(rem, name);
                }
                root.procCameraApps = cam;
                root.procScreenApps = scr;
                root.procRemoteApps = rem;
            }
        }
    }

    Timer {
        interval: Math.max(1000, Config.privacy.devicePollIntervalMs)
        running: Config.privacy.enabled && (Config.privacy.showCamera || Config.privacy.showScreen || Config.privacy.showRemoteDesktop)
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!deviceScanProc.running)
                deviceScanProc.running = true;
        }
    }
}
