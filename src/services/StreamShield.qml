pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config

Singleton {
    id: root

    // Map of normalized "0x..." address -> { address, ruleName, title, appClass, monitorName }
    property var _shieldedMap: ({})
    property var shieldedWindows: []
    readonly property int shieldedCount: shieldedWindows.length

    FileView {
        id: stateFile
        path: Quickshell.statePath("stream-shield.json")
        blockLoading: true
        printErrors: false
        onAdapterUpdated: writeAdapter()

        JsonAdapter {
            id: stateAdapter
            property bool manualArmed: false
            property list<string> pinnedMonitors: []
        }
    }

    readonly property bool manualArmed: stateAdapter.manualArmed
    readonly property var pinnedMonitors: {
        const out = [];
        const raw = stateAdapter.pinnedMonitors;
        for (let i = 0; i < raw.length; i++) {
            const s = String(raw[i] || "").trim();
            if (s && out.indexOf(s) === -1)
                out.push(s);
        }
        return out;
    }

    readonly property bool streamDetected: Privacy.screenActive || Privacy.remoteDesktopActive

    readonly property bool active: Config.streamShield.enabled && (
        Config.streamShield.alwaysProtect || manualArmed || streamDetected
    )

    readonly property var configuredMonitors: {
        const out = [];
        const raw = Config.streamShield.monitors;
        if (!raw)
            return out;
        for (let i = 0; i < raw.length; i++) {
            const s = String(raw[i] || "").trim();
            if (s && out.indexOf(s) === -1)
                out.push(s);
        }
        return out;
    }

    // Monitor selection priority:
    // 1. User-pinned monitors in UI / IPC
    // 2. Explicit Config.streamShield.monitors
    // 3. Auto-detected monitor(s) from PipeWire screencast metadata
    // 4. All monitors fallback (if fallbackAllMonitors is true)
    readonly property string monitorSource: {
        if (pinnedMonitors.length > 0)
            return "pinned";
        if (configuredMonitors.length > 0)
            return "config";
        if (Privacy.detectedStreamMonitors.length > 0)
            return "auto";
        if (Config.streamShield.fallbackAllMonitors)
            return "all";
        return "none";
    }

    readonly property var targetMonitors: {
        if (monitorSource === "pinned")
            return pinnedMonitors;
        if (monitorSource === "config")
            return configuredMonitors;
        if (monitorSource === "auto")
            return Privacy.detectedStreamMonitors;
        if (monitorSource === "all")
            return ["*"];
        return [];
    }

    readonly property string targetMonitorsSummary: {
        if (monitorSource === "all")
            return "All monitors";
        if (monitorSource === "none" || targetMonitors.length === 0)
            return "None";
        const suffix = monitorSource === "auto" ? " (auto)" : "";
        return targetMonitors.join(", ") + suffix;
    }

    readonly property var compiledRules: {
        const out = [];
        const raw = Config.streamShield.rules;
        if (!raw || !raw.length)
            return out;
        for (let i = 0; i < raw.length; i++) {
            const r = raw[i];
            if (!r)
                continue;
            const name = String(r.name || ("Rule " + (i + 1))).trim();
            const classPat = String(r.classPattern || "").trim();
            const titlePat = String(r.titlePattern || "").trim();
            if (!classPat && !titlePat)
                continue;
            let classRe = null;
            let titleRe = null;
            try {
                if (classPat)
                    classRe = new RegExp(classPat, "i");
                if (titlePat)
                    titleRe = new RegExp(titlePat, "i");
            } catch (e) {
                continue;
            }
            out.push({
                name: name,
                classRe: classRe,
                titleRe: titleRe
            });
        }
        return out;
    }

    function _normAddr(raw) {
        if (!raw)
            return "";
        const s = String(raw).trim().toLowerCase();
        if (!s)
            return "";
        return s.startsWith("0x") ? s : ("0x" + s);
    }

    function _monitorNameForToplevel(tl) {
        if (!tl)
            return "";
        if (tl.monitor && tl.monitor.name)
            return tl.monitor.name;
        if (tl.workspace && tl.workspace.monitor && tl.workspace.monitor.name)
            return tl.workspace.monitor.name;
        const ipc = tl.lastIpcObject;
        if (ipc && typeof ipc.monitor === "number") {
            const mons = Hyprland.monitors.values;
            for (let i = 0; i < mons.length; i++) {
                if (mons[i] && mons[i].id === ipc.monitor)
                    return mons[i].name || "";
            }
        }
        return "";
    }

    function _classForToplevel(tl) {
        if (!tl)
            return "";
        if (tl.wayland && tl.wayland.appId)
            return String(tl.wayland.appId);
        const ipc = tl.lastIpcObject;
        if (ipc)
            return String(ipc.class || ipc.initialClass || "");
        return "";
    }

    function _titleForToplevel(tl) {
        if (!tl)
            return "";
        if (tl.title)
            return String(tl.title);
        if (tl.wayland && tl.wayland.title)
            return String(tl.wayland.title);
        const ipc = tl.lastIpcObject;
        if (ipc)
            return String(ipc.title || ipc.initialTitle || "");
        return "";
    }

    function _monitorIsTargeted(monName) {
        if (targetMonitors.length === 0)
            return false;
        if (targetMonitors.indexOf("*") !== -1)
            return true;
        if (!monName)
            return false;
        return targetMonitors.indexOf(monName) !== -1;
    }

    function _matchRule(appClass, title) {
        const rules = compiledRules;
        for (let i = 0; i < rules.length; i++) {
            const r = rules[i];
            if (r.classRe && !r.classRe.test(appClass))
                continue;
            if (r.titleRe && !r.titleRe.test(title))
                continue;
            return r.name;
        }
        return "";
    }

    function _setNoScreenShare(addr, enabled) {
        if (!addr || !/^0x[0-9a-f]+$/i.test(addr))
            return;
        const val = enabled ? "1" : "0";
        if (Workspaces.useLua) {
            Hyprland.dispatch(
                'hl.dsp.window.set_prop({ window = "address:' + addr + '", prop = "no_screen_share", value = "' + val + '" })'
            );
        } else {
            Hyprland.dispatch("setprop address:" + addr + " no_screen_share " + val);
        }
    }

    function reconcile() {
        const toplevels = Hyprland.toplevels.values;
        const liveAddrs = {};
        const desired = {};

        for (let i = 0; i < toplevels.length; i++) {
            const tl = toplevels[i];
            if (!tl)
                continue;
            const addr = _normAddr(tl.address || (tl.lastIpcObject && tl.lastIpcObject.address));
            if (!addr)
                continue;
            liveAddrs[addr] = true;

            if (!active)
                continue;

            const monName = _monitorNameForToplevel(tl);
            if (!_monitorIsTargeted(monName))
                continue;

            const appClass = _classForToplevel(tl);
            const title = _titleForToplevel(tl);
            const ruleName = _matchRule(appClass, title);
            if (!ruleName)
                continue;

            desired[addr] = {
                address: addr,
                ruleName: ruleName,
                title: title,
                appClass: appClass,
                monitorName: monName
            };
        }

        // Unshield windows that are still alive but no longer match (tab changed,
        // moved off streaming monitor, or streaming stopped)
        for (const oldAddr in _shieldedMap) {
            if (!desired[oldAddr] && liveAddrs[oldAddr])
                _setNoScreenShare(oldAddr, false);
        }

        // Shield newly matching windows
        for (const newAddr in desired) {
            if (!_shieldedMap[newAddr])
                _setNoScreenShare(newAddr, true);
        }

        _shieldedMap = desired;

        const list = [];
        for (const k in desired)
            list.push(desired[k]);
        list.sort((a, b) => a.monitorName.localeCompare(b.monitorName) || a.ruleName.localeCompare(b.ruleName));
        shieldedWindows = list;
    }

    function scheduleReconcile(withRefresh) {
        reconcile();
        if (withRefresh) {
            Hyprland.refreshToplevels();
            refreshReconcileTimer.restart();
        }
    }

    function toggleManualArmed() {
        stateAdapter.manualArmed = !stateAdapter.manualArmed;
    }

    function setManualArmed(enabled) {
        stateAdapter.manualArmed = !!enabled;
    }

    function isMonitorExplicitlyPinned(monName) {
        return pinnedMonitors.indexOf(monName) !== -1;
    }

    function isMonitorTargeted(monName) {
        return _monitorIsTargeted(monName);
    }

    function toggleMonitor(monName) {
        const clean = String(monName || "").trim();
        if (!clean)
            return;
        const current = pinnedMonitors.slice();
        const idx = current.indexOf(clean);
        if (idx >= 0)
            current.splice(idx, 1);
        else
            current.push(clean);
        stateAdapter.pinnedMonitors = current;
    }

    function setMonitors(list) {
        const out = [];
        if (list) {
            for (let i = 0; i < list.length; i++) {
                const s = String(list[i] || "").trim();
                if (s && out.indexOf(s) === -1)
                    out.push(s);
            }
        }
        stateAdapter.pinnedMonitors = out;
    }

    function clearPinnedMonitors() {
        stateAdapter.pinnedMonitors = [];
    }

    function statusJson() {
        return JSON.stringify({
            enabled: Config.streamShield.enabled,
            active: active,
            manualArmed: manualArmed,
            streamDetected: streamDetected,
            monitorSource: monitorSource,
            targetMonitors: targetMonitors,
            shieldedCount: shieldedCount,
            shieldedWindows: shieldedWindows
        });
    }

    onActiveChanged: scheduleReconcile(true)
    onTargetMonitorsChanged: scheduleReconcile(true)
    onCompiledRulesChanged: scheduleReconcile(false)

    Connections {
        target: Workspaces
        function onUseLuaChanged() {
            if (Workspaces.useLua) {
                root._shieldedMap = ({});
                root.scheduleReconcile(true);
            }
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!root.active && root.shieldedCount === 0)
                return;
            if (!event || !event.name)
                return;
            const n = event.name;
            if (n === "windowtitle" || n === "windowtitlev2") {
                // Immediate pass + short follow-up after toplevel metadata sync
                root.scheduleReconcile(true);
            } else if (n === "openwindow"
                || n === "closewindow"
                || n === "movewindow"
                || n === "movewindowv2"
                || n === "moveworkspace"
                || n === "moveworkspacev2"
                || n === "workspace"
                || n === "workspacev2"
                || n === "activewindow"
                || n === "activewindowv2") {
                root.scheduleReconcile(true);
            }
        }
    }

    Timer {
        id: refreshReconcileTimer
        interval: 80
        repeat: false
        onTriggered: root.reconcile()
    }

    // Gentle safety sync while active in case a window moved or retitled without a rawEvent
    Timer {
        interval: 1500
        running: root.active
        repeat: true
        onTriggered: root.reconcile()
    }

    Component.onCompleted: {
        Qt.callLater(() => scheduleReconcile(true));
    }
}
