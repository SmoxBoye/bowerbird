import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.config
import qs.components

Pill {
    id: root

    required property PanelWindow panelWindow

    visible: Config.bar.showSystemTray && SystemTray.items.values.length > 0
    horizontalPadding: Math.round(8 * root.uiScale)

    function resolveTrayIcon(item) {
        if (!item || !item.icon)
            return "";
        const raw = item.icon;

        // Only validate theme icons (image://icon/<name> without ?path= or bare icon names).
        // All other image:// providers (e.g. SNI pixmaps) and file paths load directly.
        const isThemeUrl = raw.startsWith("image://icon/") && !raw.includes("?path=");
        const isBareName = !raw.includes("://") && !raw.startsWith("/");
        if (!isThemeUrl && !isBareName)
            return raw;

        const iconName = isThemeUrl ? raw.slice("image://icon/".length) : raw;
        if (Quickshell.hasThemeIcon(iconName))
            return raw;

        const entry = (item.id && (DesktopEntries.byId(item.id) || DesktopEntries.heuristicLookup(item.id)))
            || (item.title && DesktopEntries.heuristicLookup(item.title));
        if (entry && entry.icon) {
            const path = Quickshell.iconPath(entry.icon, true);
            if (path)
                return path;
        }

        return "";
    }

    function fallbackGlyph(item) {
        const key = ((item && (item.icon + " " + item.id + " " + item.title)) || "").toLowerCase();
        if (key.includes("optical") || key.includes("udisk") || key.includes("drive") || key.includes("removable"))
            return "󰋊";
        if (key.includes("network") || key.includes("wifi") || key.includes("nm-"))
            return "󰤨";
        if (key.includes("bluetooth"))
            return "󰂯";
        if (key.includes("audio") || key.includes("volume") || key.includes("sound") || key.includes("pipewire"))
            return "󰕾";
        return "󰀻";
    }

    TrayMenuPopup {
        id: trayMenu
        panelWindow: root.panelWindow
        uiScale: root.uiScale
    }

    Row {
        id: trayRow
        spacing: Math.round(4 * root.uiScale)

        Repeater {
            model: SystemTray.items

            Rectangle {
                id: trayBtn

                required property SystemTrayItem modelData

                readonly property int iconSize: Math.round(Config.bar.trayIconSize * root.uiScale)
                readonly property string resolvedIcon: root.resolveTrayIcon(modelData)
                readonly property bool menuActive: trayMenu.visible && trayMenu.trayItem === modelData

                width: iconSize + Math.round(6 * root.uiScale)
                height: iconSize + Math.round(6 * root.uiScale)
                radius: Math.max(4, Math.round((Theme.radius - 2) * root.uiScale))
                anchors.verticalCenter: parent.verticalCenter
                color: (trayHover.hovered || menuActive) ? Theme.surface : "transparent"

                Behavior on color {
                    ColorAnimation {
                        duration: Theme.animFast
                    }
                }

                IconImage {
                    id: iconImg
                    anchors.centerIn: parent
                    visible: trayBtn.resolvedIcon !== "" && status !== Image.Error
                    source: trayBtn.resolvedIcon
                    implicitSize: trayBtn.iconSize
                    asynchronous: true
                    mipmap: true
                }

                Text {
                    anchors.centerIn: parent
                    visible: !iconImg.visible
                    text: root.fallbackGlyph(trayBtn.modelData)
                    color: Theme.fg
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.max(10, trayBtn.iconSize - 1)
                    }
                }

                HoverHandler {
                    id: trayHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: {
                        if (trayBtn.modelData.hasMenu)
                            trayMenu.openFor(trayBtn.modelData, trayBtn);
                        else
                            trayBtn.modelData.activate();
                    }
                }

                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: {
                        if (trayBtn.modelData.hasMenu)
                            trayMenu.openFor(trayBtn.modelData, trayBtn);
                    }
                }

                TapHandler {
                    acceptedButtons: Qt.MiddleButton
                    onTapped: trayBtn.modelData.secondaryActivate()
                }

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => {
                        if (event.angleDelta.y !== 0)
                            trayBtn.modelData.scroll(event.angleDelta.y, false);
                        else if (event.angleDelta.x !== 0)
                            trayBtn.modelData.scroll(event.angleDelta.x, true);
                    }
                }
            }
        }
    }
}
