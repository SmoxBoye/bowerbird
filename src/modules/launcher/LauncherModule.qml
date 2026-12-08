import Quickshell
import qs.services

// Scaffold for a future app launcher overlay (PanelWindow + DesktopEntries.applications).
Scope {
    LazyLoader {
        active: ShellState.launcherOpen
        // Replace with your launcher PanelWindow component when implementing.
        Scope {}
    }
}
