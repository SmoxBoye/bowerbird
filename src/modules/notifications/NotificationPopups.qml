import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.services

PanelWindow {
    id: root

    property ShellScreen activeScreen: pickTargetScreen()
    readonly property string monitorName: activeScreen ? activeScreen.name : ""
    readonly property real uiScale: Theme.scaleForScreen(activeScreen, monitorName)

    readonly property string pos: String(Config.notifications.position || "top-right").toLowerCase()
    readonly property bool anchorBottom: pos.startsWith("bottom")
    readonly property bool anchorLeft: pos.endsWith("left")
    readonly property bool barOnSameEdge: (Config.bar.position === "bottom") === anchorBottom

    function pickTargetScreen() {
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

    ScriptModel {
        id: popupsModel
        values: Notifications.activePopups
    }

    // Track focused monitor when a fresh popup batch appears
    Connections {
        target: Notifications
        function onActivePopupsChanged() {
            if (Notifications.activePopups.length > 0 && !root.visible)
                root.activeScreen = root.pickTargetScreen();
        }
    }

    visible: !ShellState.locked
        && !ShellState.notificationsOpen
        && popupsModel.values.length > 0
        && activeScreen !== null
    screen: activeScreen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "bowerbird-notifications"
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors {
        top: !anchorBottom
        bottom: anchorBottom
        left: anchorLeft
        right: !anchorLeft
    }

    margins {
        top: !anchorBottom
            ? Math.round(((barOnSameEdge ? Theme.barHeight + 10 : 14)) * uiScale)
            : 0
        bottom: anchorBottom
            ? Math.round(((barOnSameEdge ? Theme.barHeight + 10 : 14)) * uiScale)
            : 0
        left: anchorLeft ? Math.round(14 * uiScale) : 0
        right: !anchorLeft ? Math.round(14 * uiScale) : 0
    }

    implicitWidth: Math.round(Config.notifications.popupWidth * uiScale)
    implicitHeight: Math.max(1, stackCol.implicitHeight)

    ColumnLayout {
        id: stackCol
        anchors {
            left: parent.left
            right: parent.right
            top: root.anchorBottom ? undefined : parent.top
            bottom: root.anchorBottom ? parent.bottom : undefined
        }
        spacing: Math.round(8 * root.uiScale)

        Repeater {
            model: popupsModel

            NotificationCard {
                required property var modelData
                Layout.fillWidth: true
                entry: modelData
                uiScale: root.uiScale
                isPopup: true
            }
        }
    }
}
