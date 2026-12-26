import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.services

PanelWindow {
    id: root

    required property PanelWindow panelWindow
    property real uiScale: 1.0

    property Item anchorItem: null
    property real anchorCenterX: 0
    property var trayItem: null
    property bool grabbingFocus: false
    // Backing handles paired 1:1 with stackModel rows so appending/removing never resets parent QsMenuOpeners
    property var _stackHandles: []
    // Inline accordion submenu currently expanded on the active page
    property var expandedEntry: null
    // Submenu clicked while awaiting async DBusMenu children population
    property var pendingSubmenu: null

    readonly property int accordionMaxItems: 6
    readonly property bool isSubmenu: stackModel.count > 1
    readonly property string currentTitle: stackModel.count > 0 ? stackModel.get(stackModel.count - 1).title : "Menu"
    readonly property var activeOpener: stackOpeners.count > 0 ? stackOpeners.objectAt(stackOpeners.count - 1) : null
    readonly property bool isBottomBar: Config.bar.position === "bottom"
    readonly property int maxListHeight: {
        const screenH = (panelWindow && panelWindow.screen && panelWindow.screen.height > 0)
            ? panelWindow.screen.height
            : 768;
        return Math.max(Math.round(200 * uiScale), Math.round(screenH * 0.65) - Math.round(90 * uiScale));
    }

    visible: stackModel.count > 0 && anchorItem !== null && !ShellState.locked
    screen: panelWindow ? panelWindow.screen : null
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: !visible
        ? WlrKeyboardFocus.None
        : (grabbingFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)
    WlrLayershell.namespace: "bowerbird-tray-menu"
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    onAnchorItemChanged: {
        if (!anchorItem && stackModel.count > 0)
            close();
    }

    Connections {
        target: ShellState
        function onLockedChanged() {
            if (ShellState.locked && root.stackModelCount > 0)
                root.close();
        }
        function onOverlaysClosed() {
            if (root.stackModelCount > 0)
                root.close();
        }
    }

    readonly property int stackModelCount: stackModel.count

    Timer {
        id: releaseFocusGrabTimer
        interval: 60
        repeat: false
        onTriggered: root.grabbingFocus = false
    }

    function _rootTitle(item) {
        return (item && (item.tooltipTitle || item.title || item.id)) || "Menu";
    }

    function openFor(item, anchor) {
        if (!item || !item.hasMenu || !anchor)
            return;
        if (visible && trayItem === item) {
            close();
            return;
        }
        pendingEvalTimer.stop();
        expandedEntry = null;
        pendingSubmenu = null;
        trayItem = item;
        anchorItem = anchor;
        const mapped = anchor.mapToItem(null, anchor.width / 2, 0);
        anchorCenterX = mapped ? mapped.x : 0;
        grabbingFocus = true;
        stackModel.clear();
        _stackHandles = [item.menu];
        stackModel.append({ title: _rootTitle(item) });
        entriesFlick.contentY = 0;
        releaseFocusGrabTimer.restart();
        menuCard.forceActiveFocus();
        Qt.callLater(() => menuCard.forceActiveFocus());
    }

    function onSubmenuClicked(entry) {
        if (!entry)
            return;
        if (expandedEntry === entry) {
            expandedEntry = null;
            pendingSubmenu = null;
            pendingEvalTimer.stop();
            return;
        }
        expandedEntry = null;
        pendingSubmenu = entry;
        pendingEvalTimer.restart();
        Qt.callLater(() => _evaluatePendingSubmenu(false));
    }

    function _evaluatePendingSubmenu(force) {
        const entry = pendingSubmenu;
        if (!entry)
            return;
        const kids = (subOpener.children && subOpener.children.values) ? subOpener.children.values : [];
        if (kids.length === 0 && !force)
            return;

        pendingEvalTimer.stop();

        let nonSepCount = 0;
        let hasNestedSubmenu = false;
        for (let i = 0; i < kids.length; i++) {
            const k = kids[i];
            if (!k || k.isSeparator)
                continue;
            nonSepCount++;
            if (k.hasChildren)
                hasNestedSubmenu = true;
        }

        // Dynamic A + B:
        // Small flat submenus expand inline (accordion); large or nested submenus drill down in place.
        if (nonSepCount > accordionMaxItems || hasNestedSubmenu) {
            // Append to stackModel BEFORE clearing pendingSubmenu so parent QsMenuOpeners stay alive
            // and the submenu handle stays refcounted across the transition.
            _stackHandles = _stackHandles.concat([entry]);
            stackModel.append({ title: entry.text || "Submenu" });
            expandedEntry = null;
            pendingSubmenu = null;
            entriesFlick.contentY = 0;
        } else {
            expandedEntry = entry;
            pendingSubmenu = null;
        }
    }

    function popSubmenu() {
        pendingEvalTimer.stop();
        expandedEntry = null;
        pendingSubmenu = null;
        if (stackModel.count > 1) {
            stackModel.remove(stackModel.count - 1);
            _stackHandles = _stackHandles.slice(0, _stackHandles.length - 1);
            entriesFlick.contentY = 0;
        }
    }

    function close() {
        releaseFocusGrabTimer.stop();
        grabbingFocus = false;
        pendingEvalTimer.stop();
        expandedEntry = null;
        pendingSubmenu = null;
        stackModel.clear();
        _stackHandles = [];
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

    Timer {
        id: pendingEvalTimer
        interval: 220
        repeat: false
        onTriggered: root._evaluatePendingSubmenu(true)
    }

    HyprlandFocusGrab {
        active: root.visible
        windows: [root]
        onCleared: root.close()
    }

    // ListModel preserves existing Instantiator delegates on append/remove so parent DBusMenu
    // QsMenuOpener instances are never torn down when drilling into or popping out of submenus.
    ListModel {
        id: stackModel
    }

    Instantiator {
        id: stackOpeners
        model: stackModel

        delegate: QsMenuOpener {
            required property int index
            menu: (index >= 0 && index < root._stackHandles.length) ? root._stackHandles[index] : null
        }
    }

    // Dedicated opener for the currently expanded inline accordion (or pending submenu inspection)
    QsMenuOpener {
        id: subOpener
        menu: root.expandedEntry ? root.expandedEntry : root.pendingSubmenu
    }

    Connections {
        target: subOpener.children
        function onValuesChanged() {
            if (root.pendingSubmenu)
                root._evaluatePendingSubmenu(false);
        }
    }

    // Full-screen transparent backdrop: clicking anywhere outside menuCard closes immediately
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onPressed: root.close()
    }

    Rectangle {
        id: menuCard
        readonly property int edgeMargin: Math.round(8 * root.uiScale)
        readonly property int barOffset: (root.panelWindow ? root.panelWindow.height : Math.round(Theme.barHeight * root.uiScale))
            + Math.round(6 * root.uiScale)

        width: Math.max(
            Math.round(300 * root.uiScale),
            Math.min(Math.round(520 * root.uiScale), menuColumn.implicitWidth + Math.round(20 * root.uiScale))
        )
        height: Math.max(Math.round(48 * root.uiScale), menuColumn.implicitHeight + Math.round(20 * root.uiScale))
        x: Math.round(Math.max(edgeMargin, Math.min(root.anchorCenterX - width / 2, Math.max(edgeMargin, root.width - width - edgeMargin))))
        anchors {
            bottom: root.isBottomBar ? parent.bottom : undefined
            bottomMargin: root.isBottomBar ? barOffset : 0
            top: root.isBottomBar ? undefined : parent.top
            topMargin: root.isBottomBar ? 0 : barOffset
        }
        color: Theme.bg
        radius: Math.round((Theme.radius + 2) * root.uiScale)
        border.width: 1
        border.color: Theme.muted
        focus: root.visible

        Keys.onEscapePressed: {
            if (root.isSubmenu)
                root.popSubmenu();
            else
                root.close();
        }
        Keys.onPressed: event => {
            if ((event.key === Qt.Key_Backspace || event.key === Qt.Key_Left) && root.isSubmenu) {
                root.popSubmenu();
                event.accepted = true;
            }
        }

        // Absorb clicks on card padding/separators so they don't hit the dismiss backdrop;
        // right-click inside a drilled-down submenu pops back a level.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton && root.isSubmenu)
                    root.popSubmenu();
            }
        }

        ColumnLayout {
            id: menuColumn
            anchors {
                fill: parent
                margins: Math.round(10 * root.uiScale)
            }
            spacing: Math.round(4 * root.uiScale)

            // Header: "← <Submenu Title>" when drilled down, or app title at root
            Rectangle {
                id: headerRow
                Layout.fillWidth: true
                implicitHeight: Math.round(36 * root.uiScale)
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
                        text: root.currentTitle
                        textFormat: Text.PlainText
                        color: root.isSubmenu ? Theme.accent : Theme.blue
                        elide: Text.ElideRight
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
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
                Layout.topMargin: Math.round(2 * root.uiScale)
                Layout.bottomMargin: Math.round(2 * root.uiScale)
                implicitHeight: 1
                color: Theme.muted
                opacity: 0.5
            }

            Flickable {
                id: entriesFlick
                Layout.fillWidth: true
                Layout.preferredWidth: entriesCol.implicitWidth
                Layout.preferredHeight: Math.min(entriesCol.implicitHeight, root.maxListHeight)
                contentWidth: width
                contentHeight: entriesCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: entriesCol
                    width: entriesFlick.width
                    spacing: Math.round(3 * root.uiScale)

                    Repeater {
                        model: root.activeOpener ? root.activeOpener.children : null

                        ColumnLayout {
                            id: entryGroup
                            required property QsMenuEntry modelData

                            readonly property bool isAccordionOpen: root.expandedEntry === modelData

                            Layout.fillWidth: true
                            spacing: Math.round(2 * root.uiScale)

                            TrayMenuEntryRow {
                                entry: entryGroup.modelData
                                uiScale: root.uiScale
                                compact: false
                                accordionOpen: entryGroup.isAccordionOpen
                                resolvedIcon: root.resolveEntryIcon(entryGroup.modelData.icon)
                                onActivated: entry => {
                                    if (entry.hasChildren) {
                                        root.onSubmenuClicked(entry);
                                    } else {
                                        entry.triggered();
                                        root.close();
                                    }
                                }
                            }

                            // Inline accordion children for small, flat submenus
                            RowLayout {
                                visible: entryGroup.isAccordionOpen
                                Layout.fillWidth: true
                                Layout.leftMargin: Math.round(14 * root.uiScale)
                                Layout.bottomMargin: Math.round(4 * root.uiScale)
                                spacing: Math.round(8 * root.uiScale)

                                Rectangle {
                                    Layout.fillHeight: true
                                    implicitWidth: Math.max(2, Math.round(2 * root.uiScale))
                                    radius: 1
                                    color: Theme.accent
                                    opacity: 0.65
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(2 * root.uiScale)

                                    Repeater {
                                        model: entryGroup.isAccordionOpen ? subOpener.children : null

                                        TrayMenuEntryRow {
                                            required property QsMenuEntry modelData
                                            entry: modelData
                                            uiScale: root.uiScale
                                            compact: true
                                            resolvedIcon: root.resolveEntryIcon(modelData.icon)
                                            onActivated: entry => {
                                                entry.triggered();
                                                root.close();
                                            }
                                        }
                                    }

                                    Text {
                                        visible: entryGroup.isAccordionOpen
                                            && (!subOpener.children || subOpener.children.values.length === 0)
                                        Layout.fillWidth: true
                                        Layout.leftMargin: Math.round(10 * root.uiScale)
                                        Layout.topMargin: Math.round(4 * root.uiScale)
                                        Layout.bottomMargin: Math.round(4 * root.uiScale)
                                        text: "Empty"
                                        color: Theme.muted
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        visible: !root.activeOpener || !root.activeOpener.children || root.activeOpener.children.values.length === 0
                        Layout.fillWidth: true
                        Layout.leftMargin: Math.round(12 * root.uiScale)
                        Layout.rightMargin: Math.round(12 * root.uiScale)
                        Layout.topMargin: Math.round(6 * root.uiScale)
                        Layout.bottomMargin: Math.round(6 * root.uiScale)
                        text: "No options"
                        color: Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                        }
                    }
                }
            }
        }
    }
}
