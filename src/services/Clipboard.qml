pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

Singleton {
    id: root

    property bool available: false
    property bool checked: false
    property bool loading: false
    property var entries: []
    property int revision: 0

    // Preview state for currently highlighted entry in launcher
    property string previewId: ""
    property string previewText: ""
    property string previewImageSource: ""
    property bool previewLoading: false

    // Monotonic job sequence to ignore stale callbacks from killed preview jobs
    property int _previewSeq: 0
    property var _activePreviewProc: null
    property bool _hasCachedPreviewFiles: false
    property string _lastDecodedFile: ""
    property var _actionQueue: []
    property bool _pauseSyncPending: false

    // Privacy pause: prevents clipboard watcher from recording while streaming or manually paused
    property bool manualPaused: false
    readonly property bool privacyPaused: manualPaused
        || Notifications.privacyBlurActive
        || StreamShield.active

    readonly property string runtimeDir: {
        const xdg = Quickshell.env("XDG_RUNTIME_DIR");
        return (xdg && xdg.length > 0) ? xdg : "";
    }

    readonly property string pauseFlagPath: runtimeDir ? (runtimeDir + "/bowerbird-clipboard-paused") : ""
    readonly property string previewCacheDir: runtimeDir ? (runtimeDir + "/bowerbird-clip-previews") : ""

    function _isValidEntryId(id) {
        return typeof id === "string" && /^\d+$/.test(id);
    }

    function _syncPauseFlag() {
        if (!pauseFlagPath)
            return;
        const shouldPause = Config.modules.clipboard && privacyPaused;
        if (pauseFlagProc.running) {
            _pauseSyncPending = true;
            return;
        }
        pauseFlagProc.command = shouldPause
            ? ["sh", "-c", "umask 077 && touch \"$1\"", "bowerbird-clip-pause", pauseFlagPath]
            : ["sh", "-c", "rm -f \"$1\"", "bowerbird-clip-resume", pauseFlagPath];
        pauseFlagProc.running = true;
    }

    onPrivacyPausedChanged: {
        _syncPauseFlag();
        if (privacyPaused)
            clearPreview(true);
    }
    Component.onCompleted: _syncPauseFlag()
    Component.onDestruction: {
        if (_activePreviewProc) {
            _activePreviewProc.running = false;
            _activePreviewProc.destroy();
            _activePreviewProc = null;
        }
        if (previewCacheDir && pauseFlagPath)
            Quickshell.execDetached(["sh", "-c", "rm -rf -- \"$1\" \"$2\"", "bowerbird-clip-cleanup", previewCacheDir, pauseFlagPath]);
    }

    function toggleManualPause() {
        manualPaused = !manualPaused;
    }

    function refresh() {
        if (!Config.modules.clipboard)
            return;
        if (listProc.running)
            return;
        loading = true;
        listProc.running = true;
    }

    function clearPreview(wipeCache) {
        _previewSeq++;
        if (_activePreviewProc) {
            const old = _activePreviewProc;
            _activePreviewProc = null;
            old.running = false;
        }
        previewId = "";
        previewText = "";
        previewImageSource = "";
        previewLoading = false;
        const shouldWipe = (wipeCache === undefined) ? true : !!wipeCache;
        if (shouldWipe && _hasCachedPreviewFiles && previewCacheDir) {
            _hasCachedPreviewFiles = false;
            _lastDecodedFile = "";
            _enqueueAction(["sh", "-c", "rm -rf -- \"$1\"", "bowerbird-clip-rmcache", previewCacheDir]);
        }
    }

    function requestPreview(entry) {
        if (!entry || !_isValidEntryId(entry.id)) {
            clearPreview(false);
            return;
        }
        if (previewId === entry.id && (previewText.length > 0 || previewImageSource.length > 0 || previewLoading))
            return;

        _previewSeq++;
        const seq = _previewSeq;
        if (_activePreviewProc) {
            const old = _activePreviewProc;
            _activePreviewProc = null;
            old.running = false;
        }

        const prevFile = _lastDecodedFile;
        previewId = entry.id;
        previewText = "";
        previewImageSource = "";

        if (entry.isImage) {
            // Skip decoding SVG (untrusted XML/vector) or when no private XDG_RUNTIME_DIR exists
            if (entry.imageFormat === "svg") {
                previewLoading = false;
                previewText = "SVG preview disabled (" + entry.imageMeta + ")";
                return;
            }
            if (!previewCacheDir) {
                previewLoading = false;
                previewText = "Image preview unavailable (XDG_RUNTIME_DIR unset)";
                return;
            }
            const ext = /^[a-z0-9]+$/.test(entry.imageFormat || "") ? entry.imageFormat : "png";
            const outPath = previewCacheDir + "/clip-" + entry.id + "." + ext;
            previewLoading = true;
            _hasCachedPreviewFiles = true;
            _lastDecodedFile = outPath;
            // Decode with 0700 dir permissions, 15 MiB size cap, and cleanup of the previously decoded file
            const imgScript =
                "umask 077 && mkdir -p -m 700 -- \"$1\" && " +
                "if [ -n \"$4\" ] && [ \"$4\" != \"$3\" ]; then rm -f -- \"$4\"; fi; " +
                "cliphist decode \"$2\" | head -c 15728641 > \"$3\" && " +
                "sz=$(wc -c < \"$3\") && [ \"$sz\" -gt 0 ] && [ \"$sz\" -le 15728640 ] || { rm -f -- \"$3\"; exit 1; }";
            const proc = previewProcComponent.createObject(root, {
                isImageJob: true,
                jobSeq: seq,
                targetId: entry.id,
                targetPath: outPath,
                command: ["sh", "-c", imgScript, "bowerbird-clip-img", previewCacheDir, entry.id, outPath, prevFile]
            });
            if (!proc) {
                previewLoading = false;
                return;
            }
            _activePreviewProc = proc;
            proc.running = true;
        } else {
            previewLoading = true;
            if (prevFile) {
                _lastDecodedFile = "";
                _enqueueAction(["sh", "-c", "rm -f -- \"$1\"", "bowerbird-clip-rmprev", prevFile]);
            }
            const proc = previewProcComponent.createObject(root, {
                isImageJob: false,
                jobSeq: seq,
                targetId: entry.id,
                targetPath: "",
                command: ["sh", "-c", "cliphist decode \"$1\" | head -c 2400", "bowerbird-clip-txt", entry.id]
            });
            if (!proc) {
                previewLoading = false;
                return;
            }
            _activePreviewProc = proc;
            proc.running = true;
        }
    }

    function _enqueueAction(cmd, needsRefresh) {
        _actionQueue = _actionQueue.concat([{ cmd: cmd, refresh: !!needsRefresh }]);
        _drainActionQueue();
    }

    function _drainActionQueue() {
        if (actionProc.running || _actionQueue.length === 0)
            return;
        const item = _actionQueue[0];
        _actionQueue = _actionQueue.slice(1);
        actionProc.needsRefresh = item.refresh;
        actionProc.command = item.cmd;
        actionProc.running = true;
    }

    function copyEntry(entry) {
        if (!entry || !_isValidEntryId(entry.id))
            return;
        Quickshell.execDetached(["sh", "-c", "cliphist decode \"$1\" | wl-copy", "bowerbird-clip-copy", entry.id]);
    }

    function deleteEntry(entry) {
        if (!entry || !entry.rawLine || !_isValidEntryId(entry.id))
            return;
        if (previewId === entry.id)
            clearPreview(false);
        entries = entries.filter(e => e.id !== entry.id);
        revision++;
        if (previewCacheDir) {
            _enqueueAction([
                "sh", "-c",
                "printf '%s\\n' \"$1\" | cliphist delete; rm -f -- \"$2\"/clip-\"$3\".*",
                "bowerbird-clip-del", entry.rawLine, previewCacheDir, entry.id
            ], true);
        } else {
            _enqueueAction([
                "sh", "-c",
                "printf '%s\\n' \"$1\" | cliphist delete",
                "bowerbird-clip-del", entry.rawLine
            ], true);
        }
    }

    function wipeAll() {
        clearPreview(false);
        _hasCachedPreviewFiles = false;
        _lastDecodedFile = "";
        entries = [];
        revision++;
        if (previewCacheDir) {
            _enqueueAction([
                "sh", "-c",
                "cliphist wipe && rm -rf -- \"$1\"",
                "bowerbird-clip-wipe", previewCacheDir
            ], true);
        } else {
            _enqueueAction(["cliphist", "wipe"], true);
        }
    }

    Process {
        id: pauseFlagProc
        onExited: {
            if (root._pauseSyncPending) {
                root._pauseSyncPending = false;
                root._syncPauseFlag();
            }
        }
    }

    Process {
        id: listProc
        command: ["sh", "-c", "command -v cliphist >/dev/null 2>&1 || exit 127; cliphist list | head -n 120"]

        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const lines = text.split("\n");
                const parsed = [];
                for (let i = 0; i < lines.length; i++) {
                    const raw = lines[i];
                    if (!raw || raw.length === 0)
                        continue;
                    const tabIdx = raw.indexOf("\t");
                    if (tabIdx <= 0)
                        continue;
                    const id = raw.slice(0, tabIdx).trim();
                    const body = raw.slice(tabIdx + 1);
                    const imgMatch = body.match(/^\[\[ binary data\s+(.+?)\s+(png|jpe?g|webp|gif|bmp|svg)\s+([^\]]*)\]\]$/i);
                    const isImage = imgMatch !== null || /^\[\[ binary data\b/i.test(body);
                    const imgFmt = imgMatch ? imgMatch[2].toLowerCase().replace("jpeg", "jpg") : "png";
                    const imgMeta = imgMatch ? (imgMatch[1] + " · " + imgMatch[2].toUpperCase() + (imgMatch[3] ? (" · " + imgMatch[3].trim()) : "")) : "Binary image";
                    parsed.push({
                        id: id,
                        rawLine: raw,
                        text: isImage ? ("Image (" + imgMeta + ")") : body.replace(/\s+/g, " ").trim(),
                        isImage: isImage,
                        imageFormat: imgFmt,
                        imageMeta: imgMeta
                    });
                }
                root.entries = parsed;
                root.revision++;
            }
        }

        onExited: exitCode => {
            root.loading = false;
            root.checked = true;
            root.available = (exitCode !== 127);
            if (exitCode === 127) {
                root.entries = [];
                root.revision++;
            }
        }
    }

    Component {
        id: previewProcComponent

        Process {
            id: previewJob
            property bool isImageJob: false
            property int jobSeq: 0
            property string targetId: ""
            property string targetPath: ""
            property bool exited: false
            property int exitCode: 0
            property bool outDone: false
            property bool finalized: false

            function maybeFinish() {
                if (finalized)
                    return;
                if (exited && previewJob.jobSeq !== root._previewSeq) {
                    finalized = true;
                    previewJob.destroy();
                    return;
                }
                if (!exited || (!isImageJob && !outDone))
                    return;
                finalized = true;
                if (root._activePreviewProc === previewJob)
                    root._activePreviewProc = null;
                if (previewJob.jobSeq === root._previewSeq && root.previewId === previewJob.targetId) {
                    root.previewLoading = false;
                    if (isImageJob) {
                        if (exitCode === 0 && targetPath)
                            root.previewImageSource = "file://" + targetPath;
                        else
                            root.previewText = "Image preview skipped (too large or unavailable)";
                    } else {
                        root.previewText = previewOut.text;
                    }
                }
                previewJob.destroy();
            }

            stdout: StdioCollector {
                id: previewOut
                waitForEnd: true
                onStreamFinished: {
                    previewJob.outDone = true;
                    previewJob.maybeFinish();
                }
            }

            onExited: code => {
                previewJob.exitCode = code;
                previewJob.exited = true;
                previewJob.maybeFinish();
            }
        }
    }

    Process {
        id: actionProc
        property bool needsRefresh: false
        onExited: {
            const doRefresh = needsRefresh;
            needsRefresh = false;
            if (root._actionQueue.length > 0)
                root._drainActionQueue();
            else if (doRefresh)
                root.refresh();
        }
    }
}
