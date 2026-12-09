import QtQuick
import Quickshell

Scope {
    VolumeOsd {}
    BatteryToast {}

    LazyLoader {
        activeAsync: true
        AudioOverlay {}
    }
}
