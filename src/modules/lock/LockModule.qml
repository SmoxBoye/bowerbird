import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.services

Scope {
    id: root

    property string activeMonitorName: ""
    property bool _unlocking: false

    function _initialMonitorName() {
        if (Hyprland.focusedMonitor && Hyprland.focusedMonitor.name)
            return Hyprland.focusedMonitor.name;
        const screens = Quickshell.screens;
        return (screens && screens.length > 0 && screens[0]) ? screens[0].name : "";
    }

    function _unlock() {
        _unlocking = true;
        lockWatchdog.stop();
        sessionLock.locked = false;
        auth.reset();
        ShellState.lockSecure = false;
        ShellState.lockWithGrace = false;
        ShellState.locked = false;
        _unlocking = false;
    }

    function _fallbackLock(reason) {
        console.warn("[LockModule] " + reason + " — launching fallback locker");
        _unlock();
        const cfgCmd = Config.launcher.lockCommand;
        let cmd = ["hyprlock"];
        if (cfgCmd && cfgCmd.length > 0 && String(cfgCmd[0]).indexOf("bowerbird-lock") === -1) {
            cmd = [];
            for (let i = 0; i < cfgCmd.length; i++)
                cmd.push(String(cfgCmd[i]));
        }
        Quickshell.execDetached(cmd);
    }

    function _ensureValidActiveMonitor() {
        const screens = Quickshell.screens;
        if (!screens || screens.length === 0) {
            activeMonitorName = "";
            return;
        }
        for (let i = 0; i < screens.length; i++) {
            if (screens[i] && screens[i].name === activeMonitorName)
                return;
        }
        activeMonitorName = _initialMonitorName();
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (ShellState.locked)
                root._ensureValidActiveMonitor();
        }
    }

    LockAuth {
        id: auth

        onAuthenticated: root._unlock()
        onGraceUnlocked: root._unlock()
    }

    Timer {
        id: lockWatchdog
        interval: 2000
        repeat: false
        onTriggered: {
            if (ShellState.locked && !sessionLock.secure)
                root._fallbackLock("WlSessionLock did not reach secure state in time");
        }
    }

    Connections {
        target: ShellState

        function onLockedChanged() {
            if (ShellState.locked) {
                root.activeMonitorName = root._initialMonitorName();
                auth.beginLock(ShellState.lockWithGrace);
                sessionLock.locked = true;
                if (!sessionLock.secure)
                    lockWatchdog.restart();
            } else if (sessionLock.locked && !root._unlocking) {
                root._unlock();
            }
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: false

        onSecureStateChanged: {
            ShellState.lockSecure = sessionLock.secure;
            if (sessionLock.secure)
                lockWatchdog.stop();
        }

        onLockedChanged: {
            if (!sessionLock.locked && ShellState.locked && !root._unlocking)
                root._fallbackLock("WlSessionLock unexpectedly unlocked");
        }

        LockSurface {
            lockAuth: auth
            activeMonitorName: root.activeMonitorName
            onMonitorActivated: name => {
                if (name && name.length > 0)
                    root.activeMonitorName = name;
            }
        }
    }
}
