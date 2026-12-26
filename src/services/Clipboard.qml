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

    // Privacy pause: prevents clipboard watcher from recording while streaming or manually paused
    property bool manualPaused: false
    readonly property bool privacyPaused: manualPaused
        || Notifications.privacyBlurActive
        || StreamShield.active

    readonly property string pauseFlagPath: {
        const xdg = Quickshell.env("XDG_RUNTIME_DIR");
        return (xdg && xdg.length > 0 ? xdg : "/tmp") + "/bowerbird-clipboard-paused";
    }

    function _syncPauseFlag() {
        if (!Config.modules.clipboard)
            return;
        if (privacyPaused)
            Quickshell.execDetached(["sh", "-c", "touch \"$1\"", "bowerbird-clip-pause", pauseFlagPath]);
        else
            Quickshell.execDetached(["sh", "-c", "rm -f \"$1\"", "bowerbird-clip-resume", pauseFlagPath]);
    }

    onPrivacyPausedChanged: _syncPauseFlag()
    Component.onCompleted: _syncPauseFlag()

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

    function clearPreview() {
        previewId = "";
        previewText = "";
        previewImageSource = "";
        previewLoading = false;
    }

    function requestPreview(entry) {
        if (!entry || !entry.id) {
            clearPreview();
            return;
        }
        if (previewId === entry.id && (previewText.length > 0 || previewImageSource.length > 0 || previewLoading))
            return;

        previewId = entry.id;
        previewText = "";
        previewImageSource = "";
        previewLoading = true;

        if (previewProc.running)
            previewProc.running = false;

        if (entry.isImage) {
            const ext = entry.imageFormat || "png";
            const outPath = "/tmp/bowerbird-clip-" + entry.id + "." + ext;
            previewProc.isImageJob = true;
            previewProc.targetId = entry.id;
            previewProc.targetPath = outPath;
            previewProc.command = ["sh", "-c", "cliphist decode \"$1\" > \"$2\"", "bowerbird-clip-img", entry.id, outPath];
        } else {
            previewProc.isImageJob = false;
            previewProc.targetId = entry.id;
            previewProc.targetPath = "";
            previewProc.command = ["sh", "-c", "cliphist decode \"$1\" | head -c 2400", "bowerbird-clip-txt", entry.id];
        }
        previewProc.running = true;
    }

    function copyEntry(entry) {
        if (!entry || !entry.id)
            return;
        Quickshell.execDetached(["sh", "-c", "cliphist decode \"$1\" | wl-copy", "bowerbird-clip-copy", entry.id]);
    }

    function deleteEntry(entry) {
        if (!entry || !entry.rawLine)
            return;
        if (previewId === entry.id)
            clearPreview();
        entries = entries.filter(e => e.id !== entry.id);
        revision++;
        actionProc.command = ["sh", "-c", "printf '%s\\n' \"$1\" | cliphist delete", "bowerbird-clip-del", entry.rawLine];
        actionProc.running = true;
    }

    function wipeAll() {
        clearPreview();
        entries = [];
        revision++;
        actionProc.command = ["sh", "-c", "cliphist wipe && rm -f /tmp/bowerbird-clip-*", "bowerbird-clip-wipe"];
        actionProc.running = true;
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

    Process {
        id: previewProc
        property bool isImageJob: false
        property string targetId: ""
        property string targetPath: ""

        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                if (!previewProc.isImageJob && root.previewId === previewProc.targetId) {
                    root.previewText = text;
                    root.previewLoading = false;
                }
            }
        }

        onExited: exitCode => {
            if (root.previewId !== previewProc.targetId)
                return;
            root.previewLoading = false;
            if (previewProc.isImageJob && exitCode === 0 && previewProc.targetPath)
                root.previewImageSource = "file://" + previewProc.targetPath;
        }
    }

    Process {
        id: actionProc
        onExited: root.refresh()
    }
}
