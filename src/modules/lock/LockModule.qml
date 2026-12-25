import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.services

Scope {
    id: root

    property string activeMonitorName: ""

    function _initialMonitorName() {
        if (Hyprland.focusedMonitor && Hyprland.focusedMonitor.name)
            return Hyprland.focusedMonitor.name;
        const screens = Quickshell.screens;
        return (screens && screens.length > 0 && screens[0]) ? screens[0].name : "";
    }

    function _unlock() {
        sessionLock.locked = false;
        auth.reset();
        ShellState.lockSecure = false;
        ShellState.lockWithGrace = false;
        ShellState.locked = false;
    }

    LockAuth {
        id: auth

        onAuthenticated: root._unlock()
        onGraceUnlocked: root._unlock()
    }

    Connections {
        target: ShellState

        function onLockedChanged() {
            if (ShellState.locked) {
                root.activeMonitorName = root._initialMonitorName();
                auth.beginLock(ShellState.lockWithGrace);
                sessionLock.locked = true;
            } else if (sessionLock.locked) {
                root._unlock();
            }
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: false

        onSecureStateChanged: {
            ShellState.lockSecure = sessionLock.secure;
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
