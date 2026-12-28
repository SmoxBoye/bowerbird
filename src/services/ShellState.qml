pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland

Singleton {
    id: root

    signal overlaysClosed()

    property bool doorsHeld: false
    property bool launcherOpen: false
    property string launcherInitialQuery: ""
    property bool audioOpen: false
    property bool kiwiOpen: false
    property bool networkOpen: false
    property string networkTab: "wifi"
    property bool notificationsOpen: false
    property bool notificationReplyFocused: false
    property bool privacyHistoryRequested: false
    property bool yakuSheetOpen: false
    property bool yakuSheetPoppedOut: false
    property string yakuSheetFilter: "all"
    property bool powerPopupOpen: false
    property bool caffeineActive: false
    property string compactingMonitor: ""
    property bool locked: false
    property bool lockSecure: false
    property bool lockWithGrace: false
    property string activeVerticalOsd: ""

    function toggleLauncher() {
        const next = !launcherOpen;
        closeOverlays();
        launcherInitialQuery = "";
        launcherOpen = next;
    }

    function openLauncherWithPrefix(prefix) {
        const p = String(prefix || "");
        if (launcherOpen && launcherInitialQuery === p) {
            launcherInitialQuery = "";
            launcherOpen = false;
            return;
        }
        closeOverlays();
        launcherInitialQuery = p;
        launcherOpen = true;
    }

    function toggleAudio() {
        const next = !audioOpen;
        closeOverlays();
        audioOpen = next;
    }

    function openAudio() {
        closeOverlays();
        audioOpen = true;
    }

    function toggleKiwi() {
        const next = !kiwiOpen;
        closeOverlays();
        kiwiOpen = next;
    }

    function openKiwi() {
        closeOverlays();
        kiwiOpen = true;
    }

    function toggleNetwork(tab) {
        const requestedTab = (tab && tab.length > 0 && tab !== "auto") ? tab : "";
        if (networkOpen && (!requestedTab || networkTab === requestedTab)) {
            networkOpen = false;
            return;
        }
        closeOverlays();
        if (requestedTab)
            networkTab = requestedTab;
        networkOpen = true;
    }

    function openNetwork(tab) {
        closeOverlays();
        if (tab && tab.length > 0 && tab !== "auto")
            networkTab = tab;
        networkOpen = true;
    }

    function toggleNotifications() {
        const next = !notificationsOpen;
        closeOverlays();
        notificationsOpen = next;
    }

    function openNotifications() {
        closeOverlays();
        notificationsOpen = true;
    }

    function openPrivacyHistory() {
        closeOverlays();
        privacyHistoryRequested = true;
        notificationsOpen = true;
    }

    function toggleYakuSheet() {
        if (yakuSheetPoppedOut) {
            yakuSheetPoppedOut = false;
            return;
        }
        const next = !yakuSheetOpen;
        closeOverlays();
        yakuSheetOpen = next;
    }

    function openYakuSheet() {
        if (yakuSheetPoppedOut)
            return;
        closeOverlays();
        yakuSheetOpen = true;
    }

    function popOutYakuSheet() {
        closeOverlays();
        yakuSheetPoppedOut = true;
    }

    function dockYakuSheet() {
        yakuSheetPoppedOut = false;
        closeOverlays();
        yakuSheetOpen = true;
    }

    function closeYakuSheetWindow() {
        yakuSheetPoppedOut = false;
    }

    function toggleCaffeine() {
        caffeineActive = !caffeineActive;
    }

    function lock(withGrace) {
        if (locked)
            return;
        closeOverlays();
        caffeineActive = false;
        lockWithGrace = !!withGrace;
        locked = true;
    }

    function pickFocusedScreen() {
        const focusedName = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
        const screens = Quickshell.screens;
        if (focusedName) {
            for (let i = 0; i < screens.length; i++) {
                if (screens[i] && screens[i].name === focusedName)
                    return screens[i];
            }
        }
        return screens.length > 0 ? screens[0] : null;
    }

    function pickPreferredScreen(preferredMonitors) {
        const screens = Quickshell.screens;
        const prefs = preferredMonitors || [];
        for (let p = 0; p < prefs.length; p++) {
            for (let s = 0; s < screens.length; s++) {
                if (screens[s] && screens[s].name === prefs[p])
                    return screens[s];
            }
        }
        return screens.length > 0 ? screens[0] : null;
    }

    function isoWeekNumber(dateOrYear, month, day) {
        const d = (typeof dateOrYear === "number")
            ? new Date(Date.UTC(dateOrYear, month, day))
            : new Date(Date.UTC(dateOrYear.getFullYear(), dateOrYear.getMonth(), dateOrYear.getDate()));
        const dayNum = d.getUTCDay() || 7;
        d.setUTCDate(d.getUTCDate() + 4 - dayNum);
        const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
        return Math.ceil((((d - yearStart) / 86400000) + 1) / 7);
    }

    function closeOverlays() {
        launcherOpen = false;
        launcherInitialQuery = "";
        audioOpen = false;
        kiwiOpen = false;
        networkOpen = false;
        notificationsOpen = false;
        notificationReplyFocused = false;
        privacyHistoryRequested = false;
        yakuSheetOpen = false;
        powerPopupOpen = false;
        overlaysClosed();
    }
}
