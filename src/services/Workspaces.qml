pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root

    property bool _detectedLua: false
    readonly property bool useLua: (typeof Hyprland.usingLua === "boolean") ? Hyprland.usingLua : _detectedLua

    // Fallback detection for Quickshell < 0.3 where Hyprland.usingLua is not exposed.
    Process {
        id: luaProbe
        command: ["hyprctl", "repl", "return 1"]
        running: typeof Hyprland.usingLua !== "boolean"
        stdout: SplitParser {
            onRead: data => {
                if (data && data.trim() === "1")
                    root._detectedLua = true;
            }
        }
    }

    function activateWorkspace(ws) {
        if (!ws)
            return;
        if (useLua)
            Hyprland.dispatch("hl.dsp.focus({ workspace = " + ws.id + " })");
        else
            ws.activate();
    }

    function exitHyprland() {
        if (useLua)
            Hyprland.dispatch("hl.dsp.exit()");
        else
            Hyprland.dispatch("exit");
    }

    function sortedMonitors() {
        const list = [];
        const all = Hyprland.monitors.values;
        for (let i = 0; i < all.length; i++) {
            const mon = all[i];
            if (mon && mon.name)
                list.push(mon);
        }
        list.sort((a, b) => (a.x - b.x) || (a.y - b.y));
        return list;
    }

    function workspacesForMonitor(monitorName) {
        if (!monitorName)
            return [];
        const list = [];
        const all = Hyprland.workspaces.values;
        for (let i = 0; i < all.length; i++) {
            const ws = all[i];
            if (ws && ws.id > 0 && ws.monitor && ws.monitor.name === monitorName)
                list.push(ws);
        }
        list.sort((a, b) => a.id - b.id);
        return list;
    }

    function iconForToplevel(toplevel) {
        if (!toplevel)
            return "";

        const appId = (toplevel.wayland && toplevel.wayland.appId) || (toplevel.lastIpcObject && (toplevel.lastIpcObject.class || toplevel.lastIpcObject.initialClass)) || "";
        if (!appId)
            return "";

        const entry = DesktopEntries.byId(appId) || DesktopEntries.heuristicLookup(appId);
        if (entry && entry.icon) {
            const path = Quickshell.iconPath(entry.icon, true);
            if (path)
                return path;
        }
        return Quickshell.iconPath(appId, true) || "";
    }

    function compactMonitor(monitorName) {
        const targetMonitor = monitorName || (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "");
        if (!targetMonitor || ShellState.compactingMonitor !== "")
            return;

        const all = Hyprland.workspaces.values;
        const myWorkspaces = [];
        const otherIds = {};

        for (let i = 0; i < all.length; i++) {
            const ws = all[i];
            if (!ws || ws.id <= 0)
                continue;
            if (ws.monitor && ws.monitor.name === targetMonitor)
                myWorkspaces.push(ws);
            else
                otherIds[ws.id] = true;
        }

        if (myWorkspaces.length === 0)
            return;

        myWorkspaces.sort((a, b) => a.id - b.id);

        // Compute lowest available positive IDs not occupied by other monitors.
        const targetIds = [];
        let candidate = 1;
        for (let i = 0; i < myWorkspaces.length; i++) {
            while (otherIds[candidate])
                candidate++;
            targetIds.push(candidate);
            candidate++;
        }

        let alreadyCompact = true;
        for (let i = 0; i < myWorkspaces.length; i++) {
            if (myWorkspaces[i].id !== targetIds[i]) {
                alreadyCompact = false;
                break;
            }
        }
        if (alreadyCompact)
            return;

        ShellState.compactingMonitor = targetMonitor;

        if (useLua) {
            // Hyprland Lua has an atomic workspace renumbering dispatcher that preserves
            // tiling layout, monitor assignment, and focus.
            for (let i = 0; i < myWorkspaces.length; i++) {
                const oldId = myWorkspaces[i].id;
                const newId = targetIds[i];
                if (oldId !== newId)
                    Hyprland.dispatch("hl.dsp.workspace.change_id({ workspace = " + oldId + ", id = " + newId + " })");
            }
        } else {
            let activeWsId = -1;
            const monitors = Hyprland.monitors.values;
            for (let i = 0; i < monitors.length; i++) {
                const mon = monitors[i];
                if (mon && mon.name === targetMonitor && mon.activeWorkspace) {
                    activeWsId = mon.activeWorkspace.id;
                    break;
                }
            }

            let newActiveId = -1;
            for (let i = 0; i < myWorkspaces.length; i++) {
                const ws = myWorkspaces[i];
                const oldId = ws.id;
                const newId = targetIds[i];

                if (oldId === activeWsId && oldId !== newId)
                    newActiveId = newId;

                if (oldId === newId)
                    continue;

                const windows = ws.toplevels.values;
                for (let j = 0; j < windows.length; j++) {
                    const win = windows[j];
                    if (!win || !win.address)
                        continue;
                    const addr = win.address.startsWith("0x") ? win.address : ("0x" + win.address);
                    if (!/^0x[0-9a-f]+$/i.test(addr))
                        continue;
                    Hyprland.dispatch("movetoworkspacesilent " + newId + ",address:" + addr);
                }
                Hyprland.dispatch("moveworkspacetomonitor " + newId + " " + targetMonitor);
            }

            if (newActiveId > 0)
                Hyprland.dispatch("workspace " + newActiveId);
        }

        compactResetTimer.restart();
    }

    function cycleMonitor(monitorName, delta) {
        if (!monitorName || delta === 0)
            return;

        const list = workspacesForMonitor(monitorName);
        if (list.length <= 1)
            return;

        let activeId = -1;
        const monitors = Hyprland.monitors.values;
        for (let i = 0; i < monitors.length; i++) {
            const mon = monitors[i];
            if (mon && mon.name === monitorName && mon.activeWorkspace) {
                activeId = mon.activeWorkspace.id;
                break;
            }
        }

        let currentIdx = -1;
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === activeId) {
                currentIdx = i;
                break;
            }
        }

        const step = delta > 0 ? 1 : -1;
        const nextIdx = currentIdx < 0 ? 0 : (currentIdx + step + list.length) % list.length;
        root.activateWorkspace(list[nextIdx]);
    }

    Timer {
        id: compactResetTimer
        interval: 300
        repeat: false
        onTriggered: {
            ShellState.compactingMonitor = "";
            Hyprland.refreshWorkspaces();
            Hyprland.refreshToplevels();
        }
    }
}
