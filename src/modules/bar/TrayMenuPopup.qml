import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.config

PopupWindow {
    id: root

    required property PanelWindow panelWindow
    property real uiScale: 1.0

    property Item anchorItem: null
    property var trayItem: null
    property var menuStack: []

    readonly property var currentMenu: menuStack.length > 0 ? menuStack[menuStack.length - 1] : null
    readonly property bool isSubmenu: menuStack.length > 1

    readonly property bool isBottomBar: Config.bar.position === "bottom"

    visible: currentMenu !== null && anchorItem !== null
    color: "transparent"

    anchor {
        window: root.panelWindow
        item: root.anchorItem
        edges: root.isBottomBar ? Edges.Top : Edges.Bottom
        gravity: root.isBottomBar ? Edges.Top : Edges.Bottom
        margins.top: root.isBottomBar ? 0 : Math.round(8 * root.uiScale)
        margins.bottom: root.isBottomBar ? Math.round(8 * root.uiScale) : 0
        adjustment: PopupAdjustment.Slide | PopupAdjustment.Flip
    }

    implicitWidth: Math.max(Math.round(320 * uiScale), Math.min(Math.round(520 * uiScale), menuCard.implicitWidth))
    implicitHeight: Math.max(Math.round(48 * uiScale), menuCard.implicitHeight)

    function openFor(item, anchor) {
        if (!item || !item.hasMenu || !anchor)
            return;
        if (visible && trayItem === item) {
            close();
            return;
        }
        trayItem = item;
        anchorItem = anchor;
        menuStack = [item.menu];
    }

    function pushSubmenu(entry) {
        if (!entry)
            return;
        menuStack = menuStack.concat([entry]);
    }

    function popSubmenu() {
        if (menuStack.length > 1)
            menuStack = menuStack.slice(0, menuStack.length - 1);
    }

    function close() {
        menuStack = [];
        trayItem = null;
        anchorItem = null;
    }

    function resolveEntryIcon(iconName) {
        if (!iconName)
            return "";
        const isThemeUrl = iconName.startsWith("image://icon/") && !iconName.includes("?path=");
        const isBareName = !iconName.includes("://") && !iconName.startsWith("/");
        if (!isThemeUrl && !isBareName)
            return iconName;
        const name = isThemeUrl ? iconName.slice("image://icon/".length) : iconName;
        return Quickshell.hasThemeIcon(name) ? Quickshell.iconPath(name, true) : "";
    }

    HyprlandFocusGrab {
        active: root.visible
        windows: [root]
        onCleared: root.close()
    }

    QsMenuOpener {
        id: menuOpener
        menu: root.currentMenu
    }

    Rectangle {
        id: menuCard
        anchors.fill: parent
        implicitWidth: menuColumn.implicitWidth + Math.round(20 * root.uiScale)
        implicitHeight: menuColumn.implicitHeight + Math.round(20 * root.uiScale)
        color: Theme.bg
        radius: Math.round((Theme.radius + 2) * root.uiScale)
        border.width: 1
        border.color: Theme.muted
        focus: root.visible

        Keys.onEscapePressed: root.close()

        ColumnLayout {
            id: menuColumn
            anchors {
                fill: parent
                margins: Math.round(10 * root.uiScale)
            }
            spacing: Math.round(4 * root.uiScale)

            // Header: either "← Back" for submenus or the app title (clickable to activate app)
            Rectangle {
                id: headerRow
                Layout.fillWidth: true
                implicitHeight: Math.round(38 * root.uiScale)
                implicitWidth: headerContent.implicitWidth + Math.round(24 * root.uiScale)
                radius: Math.round(Theme.radius * root.uiScale)
                color: headerHover.hovered && (root.isSubmenu || (root.trayItem && !root.trayItem.onlyMenu))
                    ? Theme.surface
                    : "transparent"

                RowLayout {
                    id: headerContent
                    anchors {
                        fill: parent
                        leftMargin: Math.round(12 * root.uiScale)
                        rightMargin: Math.round(12 * root.uiScale)
                    }
                    spacing: Math.round(10 * root.uiScale)

                    Text {
                        visible: root.isSubmenu
                        text: "󰁍"
                        color: Theme.accent
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
                            bold: true
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.isSubmenu
                            ? "Back"
                            : ((root.trayItem && (root.trayItem.tooltipTitle || root.trayItem.title || root.trayItem.id)) || "Menu")
                        color: root.isSubmenu ? Theme.accent : Theme.blue
                        elide: Text.ElideRight
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
                            bold: true
                        }
                    }
                }

                HoverHandler {
                    id: headerHover
                    cursorShape: (root.isSubmenu || (root.trayItem && !root.trayItem.onlyMenu))
                        ? Qt.PointingHandCursor
                        : Qt.ArrowCursor
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: {
                        if (root.isSubmenu) {
                            root.popSubmenu();
                        } else if (root.trayItem && !root.trayItem.onlyMenu) {
                            root.trayItem.activate();
                            root.close();
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: Math.round(3 * root.uiScale)
                Layout.bottomMargin: Math.round(3 * root.uiScale)
                implicitHeight: 1
                color: Theme.muted
                opacity: 0.5
            }

            Repeater {
                model: menuOpener.children

                Item {
                    id: entryWrapper
                    required property QsMenuEntry modelData

                    Layout.fillWidth: true
                    implicitHeight: modelData.isSeparator ? Math.round(13 * root.uiScale) : Math.round(42 * root.uiScale)
                    implicitWidth: modelData.isSeparator ? Math.round(280 * root.uiScale) : entryContent.implicitWidth + Math.round(24 * root.uiScale)

                    Rectangle {
                        visible: entryWrapper.modelData.isSeparator
                        anchors {
                            left: parent.left
                            right: parent.right
                            leftMargin: Math.round(8 * root.uiScale)
                            rightMargin: Math.round(8 * root.uiScale)
                            verticalCenter: parent.verticalCenter
                        }
                        height: 1
                        color: Theme.muted
                        opacity: 0.45
                    }

                    Rectangle {
                        visible: !entryWrapper.modelData.isSeparator
                        anchors.fill: parent
                        radius: Math.round(Theme.radius * root.uiScale)
                        color: entryHover.hovered && entryWrapper.modelData.enabled
                            ? Theme.surface
                            : "transparent"
                        opacity: entryWrapper.modelData.enabled ? 1.0 : 0.45

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.animFast
                            }
                        }

                        RowLayout {
                            id: entryContent
                            anchors {
                                fill: parent
                                leftMargin: Math.round(12 * root.uiScale)
                                rightMargin: Math.round(12 * root.uiScale)
                            }
                            spacing: Math.round(12 * root.uiScale)

                            readonly property string resolvedIcon: root.resolveEntryIcon(entryWrapper.modelData.icon)
                            readonly property bool hasButton: entryWrapper.modelData.buttonType !== QsMenuButtonType.None

                            Text {
                                visible: entryContent.hasButton
                                text: {
                                    const checked = entryWrapper.modelData.checkState === Qt.Checked;
                                    if (entryWrapper.modelData.buttonType === QsMenuButtonType.RadioButton)
                                        return checked ? "󰄴" : "󰄰";
                                    return checked ? "󰄲" : "󰄱";
                                }
                                color: entryWrapper.modelData.checkState === Qt.Checked ? Theme.accent : Theme.muted
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round((Theme.fontSize + 4) * root.uiScale)
                                }
                            }

                            IconImage {
                                visible: !entryContent.hasButton && entryContent.resolvedIcon !== ""
                                source: entryContent.resolvedIcon
                                implicitSize: Math.round(20 * root.uiScale)
                                asynchronous: true
                                mipmap: true
                            }

                            Text {
                                Layout.fillWidth: true
                                text: entryWrapper.modelData.text
                                color: Theme.fg
                                elide: Text.ElideRight
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
                                }
                            }

                            Text {
                                visible: entryWrapper.modelData.hasChildren
                                text: "󰅂"
                                color: Theme.muted
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round((Theme.fontSize + 4) * root.uiScale)
                                }
                            }
                        }

                        HoverHandler {
                            id: entryHover
                            cursorShape: entryWrapper.modelData.enabled
                                ? Qt.PointingHandCursor
                                : Qt.ArrowCursor
                        }

                        TapHandler {
                            enabled: entryWrapper.modelData.enabled
                            acceptedButtons: Qt.LeftButton
                            onTapped: {
                                if (entryWrapper.modelData.hasChildren) {
                                    root.pushSubmenu(entryWrapper.modelData);
                                } else {
                                    entryWrapper.modelData.triggered();
                                    root.close();
                                }
                            }
                        }
                    }
                }
            }

            Text {
                visible: menuOpener.children.values.length === 0
                Layout.fillWidth: true
                Layout.leftMargin: Math.round(12 * root.uiScale)
                Layout.rightMargin: Math.round(12 * root.uiScale)
                Layout.topMargin: Math.round(6 * root.uiScale)
                Layout.bottomMargin: Math.round(6 * root.uiScale)
                text: "No options"
                color: Theme.muted
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
                }
            }
        }
    }
}
