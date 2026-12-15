pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    property bool doorsHeld: false
    property bool launcherOpen: false
    property bool audioOpen: false
    property bool kiwiOpen: false
    property bool notificationsOpen: false
    property bool notificationReplyFocused: false
    property bool menuOpen: false
    property string compactingMonitor: ""

    function toggleLauncher() {
        const next = !launcherOpen;
        closeOverlays();
        launcherOpen = next;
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

    function toggleNotifications() {
        const next = !notificationsOpen;
        closeOverlays();
        notificationsOpen = next;
    }

    function openNotifications() {
        closeOverlays();
        notificationsOpen = true;
    }

    function toggleMenu() {
        const next = !menuOpen;
        closeOverlays();
        menuOpen = next;
    }

    function closeOverlays() {
        launcherOpen = false;
        audioOpen = false;
        kiwiOpen = false;
        notificationsOpen = false;
        notificationReplyFocused = false;
        menuOpen = false;
    }
}
