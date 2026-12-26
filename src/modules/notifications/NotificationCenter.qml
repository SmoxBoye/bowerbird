import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.components

PanelWindow {
    id: root

    property ShellScreen activeScreen: ShellState.pickFocusedScreen()
    property bool shown: false
    property bool slideOpen: false
    property bool grabbingFocus: false
    property int selectedIndex: 0
    property string activeTab: "notifications" // "notifications" | "dashboard" (used on compactHeight screens)

    readonly property string monitorName: activeScreen ? activeScreen.name : ""
    readonly property real uiScale: Theme.scaleForScreen(activeScreen, monitorName)
    readonly property bool isBottomBar: Config.bar.position === "bottom"
    readonly property int barClearance: Math.round(Theme.barHeight * uiScale)
    readonly property bool compactHeight: height > 0 && height < Math.round(950 * uiScale)
    readonly property bool showNotificationsPane: !compactHeight || activeTab === "notifications"
    readonly property bool showDashboardPane: !compactHeight || activeTab === "dashboard"

    SystemClock {
        id: headerClock
        precision: root.shown ? SystemClock.Seconds : SystemClock.Minutes
    }

    function open() {
        closeHideTimer.stop();
        activeScreen = ShellState.pickFocusedScreen();
        activeTab = "notifications";
        selectedIndex = 0;
        listFlick.contentY = 0;
        dashboardFlick.contentY = 0;
        calendarWidget.jumpToday();
        Notifications.markAllRead();
        grabbingFocus = true;
        shown = true;
        slideOpen = false;
        releaseFocusGrabTimer.restart();
        slideOpenTimer.restart();
        keyTarget.forceActiveFocus();
        Qt.callLater(() => keyTarget.forceActiveFocus());
    }

    function beginClose() {
        slideOpenTimer.stop();
        releaseFocusGrabTimer.stop();
        grabbingFocus = false;
        ShellState.notificationReplyFocused = false;
        slideOpen = false;
        closeHideTimer.restart();
    }

    function close() {
        if (ShellState.notificationsOpen)
            ShellState.notificationsOpen = false;
        else
            beginClose();
    }

    function ensureSelectedVisible() {
        if (!listFlick || entriesModel.values.length === 0)
            return;
        const item = listRepeater.itemAt(selectedIndex);
        if (!item)
            return;
        const maxScroll = Math.max(0, listFlick.contentHeight - listFlick.height);
        if (maxScroll <= 0) {
            listFlick.contentY = 0;
            return;
        }
        const top = item.y;
        const bottom = item.y + item.height;
        if (top < listFlick.contentY)
            listFlick.contentY = Math.max(0, top);
        else if (bottom > listFlick.contentY + listFlick.height)
            listFlick.contentY = Math.min(maxScroll, bottom - listFlick.height);
    }

    function moveSelection(delta) {
        const count = entriesModel.values.length;
        if (count === 0)
            return;
        selectedIndex = (selectedIndex + delta + count) % count;
        Qt.callLater(ensureSelectedVisible);
    }

    function selectedEntry() {
        const list = entriesModel.values;
        if (selectedIndex >= 0 && selectedIndex < list.length)
            return list[selectedIndex];
        return null;
    }

    ScriptModel {
        id: entriesModel
        values: Notifications.entries
    }

    Timer {
        id: slideOpenTimer
        interval: 16
        repeat: false
        onTriggered: {
            if (ShellState.notificationsOpen) {
                root.slideOpen = true;
                keyTarget.forceActiveFocus();
            }
        }
    }

    Timer {
        id: closeHideTimer
        interval: 190
        repeat: false
        onTriggered: {
            if (!root.slideOpen)
                root.shown = false;
        }
    }

    Timer {
        id: releaseFocusGrabTimer
        interval: 60
        repeat: false
        onTriggered: root.grabbingFocus = false
    }

    visible: shown && activeScreen !== null
    screen: activeScreen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: !slideOpen
        ? WlrKeyboardFocus.None
        : (grabbingFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)
    WlrLayershell.namespace: "bowerbird-sidebar"
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (root.shown) {
                root.activeScreen = ShellState.pickFocusedScreen();
                if (!root.activeScreen)
                    root.close();
            }
        }
    }

    Connections {
        target: ShellState
        function onNotificationsOpenChanged() {
            if (ShellState.notificationsOpen)
                root.open();
            else
                root.beginClose();
        }
    }

    Connections {
        target: Notifications
        function onEntriesChanged() {
            const count = Notifications.entries.length;
            if (count === 0)
                root.selectedIndex = 0;
            else if (root.selectedIndex >= count)
                root.selectedIndex = count - 1;
        }
    }

    Component.onCompleted: {
        if (ShellState.notificationsOpen)
            open();
    }

    // Smoothly fading dim backdrop — click outside drawer to dismiss
    Rectangle {
        anchors.fill: parent
        color: "#590f1018"
        opacity: root.slideOpen ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation {
                duration: root.slideOpen ? 200 : 165
                easing.type: Easing.OutCubic
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    // Keyboard navigation controller
    Item {
        id: keyTarget
        anchors.fill: parent
        focus: root.slideOpen && !ShellState.notificationReplyFocused

        Keys.onPressed: event => {
            if (ShellState.notificationReplyFocused)
                return;

            const key = event.key;
            if (key === Qt.Key_Escape || key === Qt.Key_Q) {
                root.close();
                event.accepted = true;
                return;
            }
            if (root.compactHeight && (key === Qt.Key_Tab || key === Qt.Key_Backtab || key === Qt.Key_H || key === Qt.Key_L || key === Qt.Key_Left || key === Qt.Key_Right)) {
                root.activeTab = (root.activeTab === "notifications") ? "dashboard" : "notifications";
                event.accepted = true;
                return;
            }
            if (root.showNotificationsPane && (key === Qt.Key_J || key === Qt.Key_Down)) {
                root.moveSelection(1);
                event.accepted = true;
                return;
            }
            if (root.showNotificationsPane && (key === Qt.Key_K || key === Qt.Key_Up)) {
                root.moveSelection(-1);
                event.accepted = true;
                return;
            }
            if (root.showNotificationsPane && (key === Qt.Key_D || key === Qt.Key_X || key === Qt.Key_Delete)) {
                const e = root.selectedEntry();
                if (e)
                    Notifications.dismissEntry(e);
                event.accepted = true;
                return;
            }
            if (root.showNotificationsPane && key === Qt.Key_R) {
                const e = root.selectedEntry();
                if (e && Notifications.canRevealEntry(e, true))
                    Notifications.toggleReveal(e);
                event.accepted = true;
                return;
            }
            if (root.showNotificationsPane && (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space)) {
                const e = root.selectedEntry();
                if (e) {
                    if (Notifications.shouldBlurEntry(e, true))
                        Notifications.toggleReveal(e);
                    else
                        Notifications.invokeDefault(e);
                }
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_B) {
                Notifications.toggleManualBlur();
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_M || key === Qt.Key_N) {
                Notifications.toggleDnd();
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_S) {
                StreamShield.toggleManualArmed();
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_BracketLeft) {
                calendarWidget.stepMonth(-1);
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_BracketRight) {
                calendarWidget.stepMonth(1);
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_T) {
                calendarWidget.jumpToday();
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_C && (event.modifiers & Qt.ShiftModifier)) {
                Notifications.clearAll();
                event.accepted = true;
                return;
            }
        }
    }

    // Flush-right slide-out drawer (full height down to the bar)
    Rectangle {
        id: drawer
        anchors {
            right: parent.right
            top: root.isBottomBar ? parent.top : undefined
            bottom: root.isBottomBar ? undefined : parent.bottom
        }
        width: Math.round(Config.notifications.centerWidth * root.uiScale)
        height: Math.max(1, parent.height - root.barClearance)
        color: Theme.bg

        transform: Translate {
            x: root.slideOpen ? 0 : drawer.width

            Behavior on x {
                NumberAnimation {
                    duration: root.slideOpen ? 210 : 170
                    easing.type: root.slideOpen ? Easing.OutCubic : Easing.InCubic
                }
            }
        }

        // Crisp left divider edge (red when streaming/privacy blur active, accent when shielding)
        Rectangle {
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
            }
            width: Math.max(1, Math.round(1.5 * root.uiScale))
            color: Notifications.privacyBlurActive
                ? Theme.red
                : (StreamShield.shieldedCount > 0 ? Theme.accent : Theme.muted)

            Behavior on color {
                ColorAnimation { duration: Theme.animFast }
            }
        }

        // Absorb clicks inside the drawer so they don't dismiss via scrim
        MouseArea {
            anchors.fill: parent
            onClicked: {
                if (!ShellState.notificationReplyFocused)
                    keyTarget.forceActiveFocus();
            }
        }

        ColumnLayout {
            anchors {
                fill: parent
                leftMargin: Math.round(16 * root.uiScale)
                rightMargin: Math.round(14 * root.uiScale)
                topMargin: Math.round(14 * root.uiScale)
                bottomMargin: Math.round(10 * root.uiScale)
            }
            spacing: Math.round(10 * root.uiScale)

            // --- 1. Header: Date, ISO Week & Live Time ---
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(8 * root.uiScale)

                Item {
                    Layout.fillWidth: true
                    implicitHeight: dateCol.implicitHeight

                    ColumnLayout {
                        id: dateCol
                        anchors.fill: parent
                        spacing: Math.round(1 * root.uiScale)

                        Text {
                            Layout.fillWidth: true
                            text: Qt.formatDateTime(headerClock.date, "dddd, dd MMM")
                            color: Theme.blue
                            elide: Text.ElideRight
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round((Theme.fontSize + 4) * root.uiScale)
                                bold: true
                            }
                        }

                        Text {
                            text: (Config.bar.showWeekNumber
                                    ? (Config.bar.weekPrefix + ShellState.isoWeekNumber(headerClock.date) + "  ·  ")
                                    : "")
                                + Qt.formatDateTime(headerClock.date, "yyyy")
                            color: Theme.muted
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                bold: true
                            }
                        }
                    }

                    HoverHandler {
                        enabled: root.compactHeight
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        enabled: root.compactHeight
                        acceptedButtons: Qt.LeftButton
                        onTapped: root.activeTab = (root.activeTab === "dashboard") ? "notifications" : "dashboard"
                    }
                }

                Text {
                    text: Qt.formatDateTime(headerClock.date, "HH:mm:ss")
                    color: Theme.accent
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 6) * root.uiScale)
                        bold: true
                    }
                }
            }

            // --- 1b. Compact 2-Tab Bar (only shown on shorter screens < 950px height) ---
            Rectangle {
                visible: root.compactHeight
                Layout.fillWidth: true
                implicitHeight: Math.round(34 * root.uiScale)
                radius: Math.round(Theme.radius * root.uiScale)
                color: Theme.surface

                RowLayout {
                    anchors {
                        fill: parent
                        margins: Math.round(3 * root.uiScale)
                    }
                    spacing: Math.round(4 * root.uiScale)

                    Rectangle {
                        readonly property bool active: root.activeTab === "notifications"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Math.max(4, Math.round((Theme.radius - 2) * root.uiScale))
                        color: active
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                            : (notifTabHover.hovered ? Theme.muted : "transparent")
                        border.width: active ? 1 : 0
                        border.color: Theme.accent

                        Row {
                            anchors.centerIn: parent
                            spacing: Math.round(6 * root.uiScale)

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Notifications.dnd ? "󰂛" : "󰂚"
                                color: parent.parent.active ? Theme.accent : Theme.muted
                                font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * root.uiScale) }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Notifications.totalCount > 0
                                    ? ("Notifications (" + Notifications.totalCount + ")")
                                    : "Notifications"
                                color: parent.parent.active ? Theme.accent : Theme.fg
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round((Theme.fontSize - 1) * root.uiScale)
                                    bold: parent.parent.active
                                }
                            }
                        }

                        HoverHandler { id: notifTabHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            acceptedButtons: Qt.LeftButton
                            onTapped: root.activeTab = "notifications"
                        }
                    }

                    Rectangle {
                        readonly property bool active: root.activeTab === "dashboard"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Math.max(4, Math.round((Theme.radius - 2) * root.uiScale))
                        color: active
                            ? Qt.rgba(Theme.blue.r, Theme.blue.g, Theme.blue.b, 0.18)
                            : (dashTabHover.hovered ? Theme.muted : "transparent")
                        border.width: active ? 1 : 0
                        border.color: Theme.blue

                        Row {
                            anchors.centerIn: parent
                            spacing: Math.round(6 * root.uiScale)

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰃭"
                                color: parent.parent.active ? Theme.blue : Theme.muted
                                font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * root.uiScale) }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Controls & Cal"
                                color: parent.parent.active ? Theme.blue : Theme.fg
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round((Theme.fontSize - 1) * root.uiScale)
                                    bold: parent.parent.active
                                }
                            }
                        }

                        HoverHandler { id: dashTabHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            acceptedButtons: Qt.LeftButton
                            onTapped: root.activeTab = "dashboard"
                        }
                    }
                }
            }

            // --- 2. Primary Quick Toggles (DND, Notif Blur, Stream Shield) ---
            SidebarQuickToggles {
                visible: root.showNotificationsPane
                Layout.fillWidth: true
                uiScale: root.uiScale
                showPrimaryRow: true
                showConnectivityRow: !root.compactHeight
                onNetworkRequested: tab => {
                    root.close();
                    Qt.callLater(() => ShellState.openNetwork(tab));
                }
            }

            // --- 3. Dashboard Widgets (Connectivity in compact mode, Media, Stats, Privacy) ---
            Flickable {
                id: dashboardFlick
                visible: root.showDashboardPane
                Layout.fillWidth: true
                Layout.fillHeight: root.compactHeight
                Layout.preferredHeight: root.compactHeight ? -1 : dashboardCol.implicitHeight
                contentWidth: width
                contentHeight: dashboardCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: root.compactHeight && contentHeight > height

                ColumnLayout {
                    id: dashboardCol
                    width: dashboardFlick.width
                    spacing: Math.round(10 * root.uiScale)

                    SidebarQuickToggles {
                        visible: root.compactHeight
                        Layout.fillWidth: true
                        uiScale: root.uiScale
                        showPrimaryRow: false
                        showConnectivityRow: true
                        onNetworkRequested: tab => {
                            root.close();
                            Qt.callLater(() => ShellState.openNetwork(tab));
                        }
                    }

                    MediaCard {
                        Layout.fillWidth: true
                        uiScale: root.uiScale
                        timerActive: root.shown
                    }

                    SidebarStatsCard {
                        Layout.fillWidth: true
                        uiScale: root.uiScale
                        onAudioRequested: {
                            root.close();
                            Qt.callLater(() => ShellState.openAudio());
                        }
                    }

                    SidebarPrivacyCard {
                        Layout.fillWidth: true
                        uiScale: root.uiScale
                    }
                }
            }

            // --- 5. Notifications Header + Scrollable Feed ---
            RowLayout {
                visible: root.showNotificationsPane
                Layout.fillWidth: true
                spacing: Math.round(8 * root.uiScale)

                Text {
                    text: Notifications.dnd ? "󰂛" : "󰂚"
                    color: Notifications.dnd ? Theme.yellow : Theme.accent
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                    }
                }

                Text {
                    text: "Notifications"
                    color: Theme.blue
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                        bold: true
                    }
                }

                Rectangle {
                    visible: Notifications.totalCount > 0
                    implicitHeight: Math.round(20 * root.uiScale)
                    implicitWidth: countTxt.implicitWidth + Math.round(12 * root.uiScale)
                    radius: Math.round(10 * root.uiScale)
                    color: Theme.surface

                    Text {
                        id: countTxt
                        anchors.centerIn: parent
                        text: String(Notifications.totalCount)
                        color: Theme.fg
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                            bold: true
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    visible: Notifications.totalCount > 0
                    implicitHeight: Math.round(26 * root.uiScale)
                    implicitWidth: clearRow.implicitWidth + Math.round(14 * root.uiScale)
                    radius: Math.round(6 * root.uiScale)
                    color: clearHover.hovered ? Theme.muted : Theme.surface

                    RowLayout {
                        id: clearRow
                        anchors.centerIn: parent
                        spacing: Math.round(5 * root.uiScale)

                        Text {
                            text: "󰎟"
                            color: clearHover.hovered ? Theme.red : Theme.muted
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                            }
                        }

                        Text {
                            text: "Clear"
                            color: Theme.fg
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                bold: true
                            }
                        }
                    }

                    HoverHandler {
                        id: clearHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: Notifications.clearAll()
                    }
                }
            }

            Item {
                visible: root.showNotificationsPane
                Layout.fillWidth: true
                Layout.fillHeight: true

                ColumnLayout {
                    visible: entriesModel.values.length === 0
                    anchors.centerIn: parent
                    spacing: Math.round(6 * root.uiScale)

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Notifications.dnd ? "󰂛" : "󰂚"
                        color: Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 18) * root.uiScale)
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Notifications.dnd ? "Do Not Disturb active" : "All clear — nest is quiet."
                        color: Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            bold: true
                        }
                    }
                }

                Flickable {
                    id: listFlick
                    visible: entriesModel.values.length > 0
                    anchors.fill: parent
                    clip: true
                    contentWidth: width
                    contentHeight: listCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: listCol
                        width: listFlick.width
                        spacing: Math.round(8 * root.uiScale)

                        Repeater {
                            id: listRepeater
                            model: entriesModel

                            NotificationCard {
                                required property var modelData
                                required property int index

                                width: listCol.width
                                entry: modelData
                                uiScale: root.uiScale
                                isPopup: false
                                selected: index === root.selectedIndex

                                onCardClicked: {
                                    root.selectedIndex = index;
                                    if (!ShellState.notificationReplyFocused)
                                        keyTarget.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
            }

            // --- 6. Calendar anchored at bottom (on dashboard tab in compact height, always on tall screens) ---
            CalendarWidget {
                id: calendarWidget
                visible: root.showDashboardPane
                Layout.fillWidth: true
                uiScale: root.uiScale
            }

            // --- 7. Keyboard hint footer ---
            Text {
                Layout.fillWidth: true
                text: root.compactHeight
                    ? (root.activeTab === "notifications"
                        ? "tab controls · j/k nav · d dismiss · r peek · b blur · m dnd"
                        : "tab notifs · [/] month · t today · b blur · m dnd · q close")
                    : "j/k nav · d dismiss · r peek · b blur · m dnd · s shield · [/] month · q close"
                color: Theme.muted
                elide: Text.ElideRight
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Math.max(10, Theme.fontSizeSmall - 1) * root.uiScale)
                }
            }
        }
    }
}
