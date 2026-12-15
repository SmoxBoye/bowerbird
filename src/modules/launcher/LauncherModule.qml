import Quickshell

Scope {
    // Incubate asynchronously in background frames after startup so first open is instant.
    LazyLoader {
        activeAsync: true
        LauncherOverlay {}
    }

    LazyLoader {
        activeAsync: true
        RiichiCheatSheet {}
    }
}
