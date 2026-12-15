import QtQuick
import Quickshell

Scope {
    NotificationPopups {}

    LazyLoader {
        activeAsync: true
        NotificationCenter {}
    }
}
