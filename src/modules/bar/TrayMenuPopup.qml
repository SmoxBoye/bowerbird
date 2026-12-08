import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.config

PopupWindow {
    id: root

    required property PanelWindow panelWindow

    property Item anchorItem: null
    property var trayItem: null
    property var menuStack: []

    readonly property var currentMenu: menuStack.length > 0 ? menuStack[menuStack.length - 1] : null
    readonly property bool isSubmenu: menuStack.length > 1

    visible: currentMenu !== null && anchorItem !== null
    color: "transparent"

    anchor {
        window: root.panelWindow
        item: root.anchorItem
        edges: Edges.Bottom
        gravity: Edges.Bottom
        margins.top: 8
        adjustment: PopupAdjustment.Slide | PopupAdjustment.Flip
    }

    implicitWidth: Math.max(320, Math.min(520, menuCard.implicitWidth))
    implicitHeight: Math.max(48, menuCard.implicitHeight)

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
        implicitWidth: menuColumn.implicitWidth + 20
        implicitHeight: menuColumn.implicitHeight + 20
        color: Theme.bg
        radius: Theme.radius + 2
        border.width: 1
        border.color: Theme.muted
        focus: root.visible

        Keys.onEscapePressed: root.close()

        ColumnLayout {
            id: menuColumn
            anchors {
                fill: parent
                margins: 10
            }
            spacing: 4

            // Header: either "← Back" for submenus or the app title (clickable to activate app)
            Rectangle {
                id: headerRow
                Layout.fillWidth: true
                implicitHeight: 38
                implicitWidth: headerContent.implicitWidth + 24
                radius: Theme.radius
                color: headerHover.hovered && (root.isSubmenu || (root.trayItem && !root.trayItem.onlyMenu))
                    ? Theme.surface
                    : "transparent"

                RowLayout {
                    id: headerContent
                    anchors {
                        fill: parent
                        leftMargin: 12
                        rightMargin: 12
                    }
                    spacing: 10

                    Text {
                        visible: root.isSubmenu
                        text: "󰁍"
                        color: Theme.accent
                        font {
                            family: Theme.fontFamily
                            pixelSize: Theme.fontSize + 2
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
                            pixelSize: Theme.fontSize + 2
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
                Layout.topMargin: 3
                Layout.bottomMargin: 3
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
                    implicitHeight: modelData.isSeparator ? 13 : 42
                    implicitWidth: modelData.isSeparator ? 280 : entryContent.implicitWidth + 24

                    Rectangle {
                        visible: entryWrapper.modelData.isSeparator
                        anchors {
                            left: parent.left
                            right: parent.right
                            leftMargin: 8
                            rightMargin: 8
                            verticalCenter: parent.verticalCenter
                        }
                        height: 1
                        color: Theme.muted
                        opacity: 0.45
                    }

                    Rectangle {
                        visible: !entryWrapper.modelData.isSeparator
                        anchors.fill: parent
                        radius: Theme.radius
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
                                leftMargin: 12
                                rightMargin: 12
                            }
                            spacing: 12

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
                                    pixelSize: Theme.fontSize + 4
                                }
                            }

                            IconImage {
                                visible: !entryContent.hasButton && entryContent.resolvedIcon !== ""
                                source: entryContent.resolvedIcon
                                implicitSize: 20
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
                                    pixelSize: Theme.fontSize + 2
                                }
                            }

                            Text {
                                visible: entryWrapper.modelData.hasChildren
                                text: "󰅂"
                                color: Theme.muted
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Theme.fontSize + 4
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
                Layout.leftMargin: 12
                Layout.rightMargin: 12
                Layout.topMargin: 6
                Layout.bottomMargin: 6
                text: "No options"
                color: Theme.muted
                font {
                    family: Theme.fontFamily
                    pixelSize: Theme.fontSize + 2
                }
            }
        }
    }
}
