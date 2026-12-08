import QtQuick
import Quickshell
import qs.config

Scope {
    id: root

    property ShellScreen activeScreen: null
    property bool settledOnFallback: false

    function findScreen(name) {
        if (!name)
            return null;
        const screens = Quickshell.screens;
        for (let i = 0; i < screens.length; i++) {
            if (screens[i] && screens[i].name === name)
                return screens[i];
        }
        return null;
    }

    function bestAvailableScreen() {
        const prefs = Config.bar.preferredMonitors;
        for (let i = 0; i < prefs.length; i++) {
            const match = findScreen(prefs[i]);
            if (match)
                return match;
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
    }

    function reconcileScreens() {
        const prefs = Config.bar.preferredMonitors;
        const primaryName = prefs && prefs.length > 0 ? prefs[0] : "";

        if (!primaryName) {
            graceTimer.stop();
            settledOnFallback = false;
            activeScreen = bestAvailableScreen();
            return;
        }

        const primary = findScreen(primaryName);
        if (primary) {
            graceTimer.stop();
            settledOnFallback = false;
            activeScreen = primary;
            return;
        }

        if (Quickshell.screens.length === 0) {
            graceTimer.stop();
            settledOnFallback = false;
            activeScreen = null;
            return;
        }

        if (settledOnFallback) {
            activeScreen = bestAvailableScreen();
            return;
        }

        // Primary monitor is missing and we haven't timed out yet: hide bar during grace window
        // so wake-from-sleep / boot doesn't flash the bar onto DP-3 before HDMI-A-1 initializes.
        activeScreen = null;
        if (!graceTimer.running) {
            const waitMs = Math.max(0, Config.bar.primaryWaitMs);
            if (waitMs === 0) {
                settledOnFallback = true;
                activeScreen = bestAvailableScreen();
            } else {
                graceTimer.interval = waitMs;
                graceTimer.start();
            }
        }
    }

    Timer {
        id: graceTimer
        interval: Math.max(1000, Config.bar.primaryWaitMs)
        repeat: false
        onTriggered: {
            const prefs = Config.bar.preferredMonitors;
            const primaryName = prefs && prefs.length > 0 ? prefs[0] : "";
            if (primaryName && root.findScreen(primaryName)) {
                root.reconcileScreens();
            } else {
                root.settledOnFallback = true;
                root.activeScreen = root.bestAvailableScreen();
            }
        }
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            root.reconcileScreens();
        }
    }

    Connections {
        target: Config.bar
        function onPreferredMonitorsChanged() {
            root.settledOnFallback = false;
            root.reconcileScreens();
        }
    }

    Component.onCompleted: reconcileScreens()

    Variants {
        model: root.activeScreen ? [root.activeScreen] : []

        Bar {
            required property ShellScreen modelData
            screen: modelData
        }
    }
}
