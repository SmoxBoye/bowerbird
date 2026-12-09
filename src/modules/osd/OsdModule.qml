import QtQuick
import Quickshell

Scope {
    VolumeOsd {}

    LazyLoader {
        activeAsync: true
        AudioOverlay {}
    }
}
