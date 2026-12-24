import QtQuick
import Quickshell

Scope {
    VolumeOsd {}
    KiwiOsd {}
    BatteryToast {}

    LazyLoader {
        activeAsync: true
        AudioOverlay {}
    }

    LazyLoader {
        activeAsync: true
        KiwiOverlay {}
    }

    LazyLoader {
        activeAsync: true
        NetworkOverlay {}
    }
}
