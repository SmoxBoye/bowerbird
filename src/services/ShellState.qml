pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    property bool doorsHeld: false
    property bool launcherOpen: false
    property bool menuOpen: false
    property string compactingMonitor: ""

    function toggleLauncher() {
        const next = !launcherOpen;
        closeOverlays();
        launcherOpen = next;
    }

    function toggleMenu() {
        const next = !menuOpen;
        closeOverlays();
        menuOpen = next;
    }

    function closeOverlays() {
        launcherOpen = false;
        menuOpen = false;
    }
}
