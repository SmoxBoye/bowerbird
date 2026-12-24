import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.config

PanelWindow {
    id: root

    required property PanelWindow panelWindow
    property real uiScale: 1.0

    property Item anchorItem: null
    property real anchorCenterX: 0
    property var trayItem: null
    property bool grabbingFocus: false
    // Each stack entry: { handle: QsMenuHandle, title: string }
    property var menuStack: []
    // Inline accordion submenu currently expanded on the active page
    property var expandedEntry: null
    // Submenu clicked while awaiting async DBusMenu children population
    property var pendingSubmenu: null

    readonly property int accordionMaxItems: 6
    readonly property bool isSubmenu: menuStack.length > 1
    readonly property var currentPage: menuStack.length > 0 ? menuStack[menuStack.length - 1] : null
    readonly property var activeOpener: stackOpeners.count > 0 ? stackOpeners.objectAt(stackOpeners.count - 1) : null
    readonly property bool isBottomBar: Config.bar.position === "bottom"
    readonly property int maxListHeight: {
        const screenH = (panelWindow && panelWindow.screen && panelWindow.screen.height > 0)
            ? panelWindow.screen.height
            : 768;
        return Math.max(Math.round(200 * uiScale), Math.round(screenH * 0.65) - Math.round(90 * uiScale));
    }

    visible: currentPage !== null && anchorItem !== null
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
        menuStack = [{ handle: item.menu, title: _rootTitle(item) }];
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
            // Push onto menuStack BEFORE clearing pendingSubmenu so the DBusMenu opener stays refcounted.
            menuStack = menuStack.concat([{ handle: entry, title: entry.text || "Submenu" }]);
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
        if (menuStack.length > 1) {
            menuStack = menuStack.slice(0, menuStack.length - 1);
            entriesFlick.contentY = 0;
        }
    }

    function close() {
        releaseFocusGrabTimer.stop();
        grabbingFocus = false;
        pendingEvalTimer.stop();
        expandedEntry = null;
        pendingSubmenu = null;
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

    // Keep one QsMenuOpener alive per level in menuStack so parent DBusMenu nodes
    // are never torn down when drilling into submenus.
    Instantiator {
        id: stackOpeners
        model: root.menuStack.length

        delegate: QsMenuOpener {
            required property int index
            menu: (index >= 0 && index < root.menuStack.length) ? root.menuStack[index].handle : null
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
                        text: root.currentPage ? root.currentPage.title : "Menu"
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

                            Item {
                                id: entryWrapper
                                Layout.fillWidth: true
                                implicitHeight: entryGroup.modelData.isSeparator
                                    ? Math.round(11 * root.uiScale)
                                    : Math.round(38 * root.uiScale)
                                implicitWidth: entryGroup.modelData.isSeparator
                                    ? Math.round(260 * root.uiScale)
                                    : entryContent.implicitWidth + Math.round(24 * root.uiScale)

                                Rectangle {
                                    visible: entryGroup.modelData.isSeparator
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
                                    visible: !entryGroup.modelData.isSeparator
                                    anchors.fill: parent
                                    radius: Math.round(Theme.radius * root.uiScale)
                                    color: (entryHover.hovered && entryGroup.modelData.enabled) || entryGroup.isAccordionOpen
                                        ? Theme.surface
                                        : "transparent"
                                    opacity: entryGroup.modelData.enabled ? 1.0 : 0.45

                                    Behavior on color {
                                        ColorAnimation { duration: Theme.animFast }
                                    }

                                    RowLayout {
                                        id: entryContent
                                        anchors {
                                            fill: parent
                                            leftMargin: Math.round(12 * root.uiScale)
                                            rightMargin: Math.round(12 * root.uiScale)
                                        }
                                        spacing: Math.round(10 * root.uiScale)

                                        readonly property string resolvedIcon: root.resolveEntryIcon(entryGroup.modelData.icon)
                                        readonly property bool hasButton: entryGroup.modelData.buttonType !== QsMenuButtonType.None

                                        Text {
                                            visible: entryContent.hasButton
                                            text: {
                                                const checked = entryGroup.modelData.checkState === Qt.Checked;
                                                if (entryGroup.modelData.buttonType === QsMenuButtonType.RadioButton)
                                                    return checked ? "󰄴" : "󰄰";
                                                return checked ? "󰄲" : "󰄱";
                                            }
                                            color: entryGroup.modelData.checkState === Qt.Checked ? Theme.accent : Theme.muted
                                            font {
                                                family: Theme.fontFamily
                                                pixelSize: Math.round((Theme.fontSize + 3) * root.uiScale)
                                            }
                                        }

                                        IconImage {
                                            visible: !entryContent.hasButton && entryContent.resolvedIcon !== ""
                                            source: entryContent.resolvedIcon
                                            implicitSize: Math.round(18 * root.uiScale)
                                            asynchronous: true
                                            mipmap: true
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: entryGroup.modelData.text
                                            color: entryGroup.isAccordionOpen ? Theme.accent : Theme.fg
                                            elide: Text.ElideRight
                                            font {
                                                family: Theme.fontFamily
                                                pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                                                bold: entryGroup.isAccordionOpen
                                            }
                                        }

                                        Text {
                                            visible: entryGroup.modelData.hasChildren
                                            text: entryGroup.isAccordionOpen ? "󰅀" : "󰅂"
                                            color: entryGroup.isAccordionOpen ? Theme.accent : Theme.muted
                                            font {
                                                family: Theme.fontFamily
                                                pixelSize: Math.round((Theme.fontSize + 3) * root.uiScale)
                                            }
                                        }
                                    }

                                    HoverHandler {
                                        id: entryHover
                                        cursorShape: entryGroup.modelData.enabled
                                            ? Qt.PointingHandCursor
                                            : Qt.ArrowCursor
                                    }

                                    TapHandler {
                                        enabled: entryGroup.modelData.enabled
                                        acceptedButtons: Qt.LeftButton
                                        onTapped: {
                                            if (entryGroup.modelData.hasChildren) {
                                                root.onSubmenuClicked(entryGroup.modelData);
                                            } else {
                                                entryGroup.modelData.triggered();
                                                root.close();
                                            }
                                        }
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

                                        Item {
                                            id: subItemWrapper
                                            required property QsMenuEntry modelData

                                            Layout.fillWidth: true
                                            implicitHeight: modelData.isSeparator
                                                ? Math.round(9 * root.uiScale)
                                                : Math.round(34 * root.uiScale)
                                            implicitWidth: modelData.isSeparator
                                                ? Math.round(200 * root.uiScale)
                                                : subItemContent.implicitWidth + Math.round(20 * root.uiScale)

                                            Rectangle {
                                                visible: subItemWrapper.modelData.isSeparator
                                                anchors {
                                                    left: parent.left
                                                    right: parent.right
                                                    leftMargin: Math.round(6 * root.uiScale)
                                                    rightMargin: Math.round(6 * root.uiScale)
                                                    verticalCenter: parent.verticalCenter
                                                }
                                                height: 1
                                                color: Theme.muted
                                                opacity: 0.4
                                            }

                                            Rectangle {
                                                visible: !subItemWrapper.modelData.isSeparator
                                                anchors.fill: parent
                                                radius: Math.round((Theme.radius - 1) * root.uiScale)
                                                color: subItemHover.hovered && subItemWrapper.modelData.enabled
                                                    ? Theme.surface
                                                    : "transparent"
                                                opacity: subItemWrapper.modelData.enabled ? 1.0 : 0.45

                                                RowLayout {
                                                    id: subItemContent
                                                    anchors {
                                                        fill: parent
                                                        leftMargin: Math.round(10 * root.uiScale)
                                                        rightMargin: Math.round(10 * root.uiScale)
                                                    }
                                                    spacing: Math.round(8 * root.uiScale)

                                                    readonly property string resolvedIcon: root.resolveEntryIcon(subItemWrapper.modelData.icon)
                                                    readonly property bool hasButton: subItemWrapper.modelData.buttonType !== QsMenuButtonType.None

                                                    Text {
                                                        visible: subItemContent.hasButton
                                                        text: {
                                                            const checked = subItemWrapper.modelData.checkState === Qt.Checked;
                                                            if (subItemWrapper.modelData.buttonType === QsMenuButtonType.RadioButton)
                                                                return checked ? "󰄴" : "󰄰";
                                                            return checked ? "󰄲" : "󰄱";
                                                        }
                                                        color: subItemWrapper.modelData.checkState === Qt.Checked ? Theme.accent : Theme.muted
                                                        font {
                                                            family: Theme.fontFamily
                                                            pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
                                                        }
                                                    }

                                                    IconImage {
                                                        visible: !subItemContent.hasButton && subItemContent.resolvedIcon !== ""
                                                        source: subItemContent.resolvedIcon
                                                        implicitSize: Math.round(16 * root.uiScale)
                                                        asynchronous: true
                                                        mipmap: true
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: subItemWrapper.modelData.text
                                                        color: Theme.fg
                                                        elide: Text.ElideRight
                                                        font {
                                                            family: Theme.fontFamily
                                                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                                        }
                                                    }
                                                }

                                                HoverHandler {
                                                    id: subItemHover
                                                    cursorShape: subItemWrapper.modelData.enabled
                                                        ? Qt.PointingHandCursor
                                                        : Qt.ArrowCursor
                                                }

                                                TapHandler {
                                                    enabled: subItemWrapper.modelData.enabled
                                                    acceptedButtons: Qt.LeftButton
                                                    onTapped: {
                                                        subItemWrapper.modelData.triggered();
                                                        root.close();
                                                    }
                                                }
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
