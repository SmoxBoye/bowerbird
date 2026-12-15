import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.services

PanelWindow {
    id: root

    property ShellScreen activeScreen: pickFocusedScreen()
    property bool shown: false
    property bool slideOpen: false
    property bool grabbingFocus: false
    property int selectedIndex: 0
    property bool shieldExpanded: false

    readonly property string monitorName: activeScreen ? activeScreen.name : ""
    readonly property real uiScale: Theme.scaleForScreen(activeScreen, monitorName)
    readonly property bool isBottomBar: Config.bar.position === "bottom"
    readonly property int barClearance: Math.round(Theme.barHeight * uiScale)

    readonly property bool showShieldDetails: shieldExpanded
        || StreamShield.streamDetected
        || StreamShield.manualArmed
        || StreamShield.shieldedCount > 0

    readonly property var activeCaptureRows: {
        const rows = [];
        if (Privacy.cameraActive) {
            rows.push({
                kind: "camera",
                glyph: "󰄀",
                title: "Webcam",
                apps: Privacy.cameraApps.join(", "),
                accent: Theme.red
            });
        }
        if (Privacy.screenActive) {
            rows.push({
                kind: "screen",
                glyph: "󰍹",
                title: "Screen Share / Recording",
                apps: Privacy.screenApps.join(", "),
                accent: Theme.red
            });
        }
        if (Privacy.remoteDesktopActive) {
            rows.push({
                kind: "remote",
                glyph: "󰢹",
                title: "Remote Desktop",
                apps: Privacy.remoteDesktopApps.join(", "),
                accent: Theme.red
            });
        }
        if (Privacy.micActive) {
            rows.push({
                kind: "mic",
                glyph: Privacy.micMuted ? "󰍭" : "󰍬",
                title: Privacy.micMuted ? "Microphone (Muted)" : "Microphone",
                apps: Privacy.micApps.join(", "),
                accent: Privacy.micMuted ? Theme.yellow : Theme.red
            });
        }
        if (Privacy.audioCaptureActive) {
            rows.push({
                kind: "audio",
                glyph: "󰕾",
                title: "System Audio Capture",
                apps: Privacy.audioCaptureApps.join(", "),
                accent: Theme.yellow
            });
        }
        return rows;
    }

    SystemClock {
        id: headerClock
        precision: root.shown ? SystemClock.Seconds : SystemClock.Minutes
    }

    function isoWeekNumber(date) {
        const d = new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()));
        const dayNum = d.getUTCDay() || 7;
        d.setUTCDate(d.getUTCDate() + 4 - dayNum);
        const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
        return Math.ceil((((d - yearStart) / 86400000) + 1) / 7);
    }

    function pickFocusedScreen() {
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

    function open() {
        closeHideTimer.stop();
        activeScreen = pickFocusedScreen();
        selectedIndex = 0;
        listFlick.contentY = 0;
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
            if (ShellState.notificationsOpen)
                root.slideOpen = true;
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

    visible: shown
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
            if (key === Qt.Key_J || key === Qt.Key_Down) {
                root.moveSelection(1);
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_K || key === Qt.Key_Up) {
                root.moveSelection(-1);
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_D || key === Qt.Key_X || key === Qt.Key_Delete) {
                const e = root.selectedEntry();
                if (e)
                    Notifications.dismissEntry(e);
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_R) {
                const e = root.selectedEntry();
                if (e && Notifications.canRevealEntry(e, true))
                    Notifications.toggleReveal(e);
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) {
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

                ColumnLayout {
                    Layout.fillWidth: true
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
                                ? (Config.bar.weekPrefix + root.isoWeekNumber(headerClock.date) + "  ·  ")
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

            // --- 2. Quick Toggles: DND, Notif Blur, Stream Shield ---
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(8 * root.uiScale)

                // Do Not Disturb
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(36 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: Notifications.dnd
                        ? Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.16)
                        : (dndHover.hovered ? Theme.muted : Theme.surface)
                    border.width: Notifications.dnd ? 1 : 0
                    border.color: Theme.yellow

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: Math.round(6 * root.uiScale)

                        Text {
                            text: Notifications.dnd ? "󰂛" : "󰂚"
                            color: Notifications.dnd ? Theme.yellow : Theme.muted
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            }
                        }

                        Text {
                            text: Notifications.dnd ? "DND On" : "DND"
                            color: Notifications.dnd ? Theme.yellow : Theme.fg
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                bold: true
                            }
                        }
                    }

                    HoverHandler {
                        id: dndHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: Notifications.toggleDnd()
                    }
                }

                // Notification Privacy Blur
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(36 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: Notifications.privacyBlurActive
                        ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.16)
                        : (blurHover.hovered ? Theme.muted : Theme.surface)
                    border.width: Notifications.privacyBlurActive ? 1 : 0
                    border.color: Theme.red

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: Math.round(6 * root.uiScale)

                        Text {
                            text: Notifications.privacyBlurActive ? "󰗹" : "󰈈"
                            color: Notifications.privacyBlurActive ? Theme.red : Theme.muted
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            }
                        }

                        Text {
                            text: Notifications.streamDetected
                                ? "Blur (Auto)"
                                : (Notifications.manualPrivacyBlur ? "Blur On" : "Blur")
                            color: Notifications.privacyBlurActive ? Theme.red : Theme.fg
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                bold: true
                            }
                        }
                    }

                    HoverHandler {
                        id: blurHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: Notifications.toggleManualBlur()
                    }
                }

                // Stream Shield Arm / Auto
                Rectangle {
                    visible: Config.streamShield.enabled
                    Layout.fillWidth: true
                    implicitHeight: Math.round(36 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: StreamShield.active
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                        : (shieldToggleHover.hovered ? Theme.muted : Theme.surface)
                    border.width: StreamShield.active ? 1 : 0
                    border.color: Theme.accent

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: Math.round(6 * root.uiScale)

                        Text {
                            text: "󰒃"
                            color: StreamShield.active ? Theme.accent : Theme.muted
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            }
                        }

                        Text {
                            text: StreamShield.manualArmed
                                ? "Shield On"
                                : (StreamShield.active ? "Shield Auto" : "Shield")
                            color: StreamShield.active ? Theme.accent : Theme.fg
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                bold: true
                            }
                        }
                    }

                    HoverHandler {
                        id: shieldToggleHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: StreamShield.toggleManualArmed()
                    }
                }
            }

            // --- 3. System Stats & Peripherals Overview ---
            Rectangle {
                visible: Config.stats.showCpu || Config.stats.showMem || Config.stats.showCpuTemp
                    || Config.stats.showMouseBattery || Config.stats.showHeadsetBattery
                Layout.fillWidth: true
                implicitHeight: statsOverviewCol.implicitHeight + Math.round(16 * root.uiScale)
                radius: Math.round(Theme.radius * root.uiScale)
                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.65)
                border.width: 1
                border.color: Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.4)

                ColumnLayout {
                    id: statsOverviewCol
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: Math.round(8 * root.uiScale)
                    }
                    spacing: Math.round(6 * root.uiScale)

                    // CPU / RAM / Temp row (always live inside sidebar)
                    RowLayout {
                        visible: Config.stats.showCpu || Config.stats.showMem || Config.stats.showCpuTemp
                        Layout.fillWidth: true
                        spacing: Math.round(8 * root.uiScale)

                        Rectangle {
                            visible: Config.stats.showCpu
                            Layout.fillWidth: true
                            implicitHeight: Math.round(28 * root.uiScale)
                            radius: Math.round(6 * root.uiScale)
                            color: Theme.bg

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: Math.round(6 * root.uiScale)

                                Text {
                                    text: ""
                                    color: Math.round(SystemStats.cpuUsage) >= 85 ? Theme.red : Theme.yellow
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                    }
                                }

                                Text {
                                    text: Math.round(SystemStats.cpuUsage) + "%"
                                    color: Theme.fg
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                        bold: true
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: Config.stats.showMem
                            Layout.fillWidth: true
                            implicitHeight: Math.round(28 * root.uiScale)
                            radius: Math.round(6 * root.uiScale)
                            color: Theme.bg

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: Math.round(6 * root.uiScale)

                                Text {
                                    text: ""
                                    color: SystemStats.memUsage >= 85 ? Theme.red : Theme.accent
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                    }
                                }

                                Text {
                                    text: SystemStats.memUsage + "%"
                                    color: Theme.fg
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                        bold: true
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: Config.stats.showCpuTemp && SystemStats.cpuTemp >= 0
                            Layout.fillWidth: true
                            implicitHeight: Math.round(28 * root.uiScale)
                            radius: Math.round(6 * root.uiScale)
                            color: Theme.bg

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: Math.round(5 * root.uiScale)

                                Text {
                                    text: ""
                                    color: SystemStats.cpuTemp >= 85
                                        ? Theme.red
                                        : (SystemStats.cpuTemp >= 70 ? Theme.yellow : Theme.blue)
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                    }
                                }

                                Text {
                                    text: SystemStats.cpuTemp + "°C"
                                    color: Theme.fg
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                        bold: true
                                    }
                                }
                            }
                        }
                    }

                    // Wireless Mouse & Headset battery row
                    RowLayout {
                        visible: Config.stats.showMouseBattery || Config.stats.showHeadsetBattery
                        Layout.fillWidth: true
                        spacing: Math.round(8 * root.uiScale)

                        Rectangle {
                            visible: Config.stats.showMouseBattery
                            Layout.fillWidth: true
                            implicitHeight: Math.round(30 * root.uiScale)
                            radius: Math.round(6 * root.uiScale)
                            color: Theme.bg

                            RowLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: Math.round(10 * root.uiScale)
                                    rightMargin: Math.round(10 * root.uiScale)
                                }
                                spacing: Math.round(6 * root.uiScale)

                                Text {
                                    text: "󰍽"
                                    color: Power.mouseLow
                                        ? Theme.red
                                        : (Power.mouseCharging ? Theme.green : Theme.yellow)
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: "Mouse"
                                    color: Theme.muted
                                    elide: Text.ElideRight
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                    }
                                }

                                Text {
                                    text: Power.mouseLabel
                                    color: Power.mouseLow
                                        ? Theme.red
                                        : (Power.mouseCharging ? Theme.green : Theme.fg)
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                        bold: true
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: Config.stats.showHeadsetBattery
                            Layout.fillWidth: true
                            implicitHeight: Math.round(30 * root.uiScale)
                            radius: Math.round(6 * root.uiScale)
                            color: headsetBtnHover.hovered ? Theme.muted : Theme.bg

                            RowLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: Math.round(10 * root.uiScale)
                                    rightMargin: Math.round(10 * root.uiScale)
                                }
                                spacing: Math.round(6 * root.uiScale)

                                Text {
                                    text: "󰋋"
                                    color: Power.headsetLow
                                        ? Theme.red
                                        : (Power.headsetCharging ? Theme.green : Theme.yellow)
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: "Headset"
                                    color: Theme.muted
                                    elide: Text.ElideRight
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                    }
                                }

                                Text {
                                    text: Power.headsetLabel
                                    color: Power.headsetLow
                                        ? Theme.red
                                        : (Power.headsetCharging ? Theme.green : Theme.fg)
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                        bold: true
                                    }
                                }
                            }

                            HoverHandler {
                                id: headsetBtnHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            TapHandler {
                                acceptedButtons: Qt.LeftButton
                                onTapped: {
                                    root.close();
                                    Qt.callLater(() => ShellState.openAudio());
                                }
                            }
                        }
                    }
                }
            }

            // --- 4. Privacy Active Capture & Stream Shield Card ---
            Rectangle {
                visible: Privacy.anyActive || Config.streamShield.enabled
                Layout.fillWidth: true
                implicitHeight: privacyCol.implicitHeight + Math.round(16 * root.uiScale)
                radius: Math.round(Theme.radius * root.uiScale)
                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
                border.width: (Privacy.criticalActive || StreamShield.shieldedCount > 0) ? 1 : 1
                border.color: Privacy.criticalActive
                    ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.7)
                    : (StreamShield.shieldedCount > 0
                        ? Theme.accent
                        : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.4))

                ColumnLayout {
                    id: privacyCol
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: Math.round(8 * root.uiScale)
                    }
                    spacing: Math.round(6 * root.uiScale)

                    // Active capture rows (Webcam, Screen Share, Mic + Mute, Remote Desktop, Audio Capture)
                    Repeater {
                        model: root.activeCaptureRows

                        Rectangle {
                            id: capRow
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: capRowLayout.implicitHeight + Math.round(10 * root.uiScale)
                            radius: Math.round(6 * root.uiScale)
                            color: Theme.bg

                            RowLayout {
                                id: capRowLayout
                                anchors {
                                    fill: parent
                                    leftMargin: Math.round(10 * root.uiScale)
                                    rightMargin: Math.round(8 * root.uiScale)
                                    topMargin: Math.round(5 * root.uiScale)
                                    bottomMargin: Math.round(5 * root.uiScale)
                                }
                                spacing: Math.round(8 * root.uiScale)

                                Text {
                                    text: capRow.modelData.glyph
                                    color: capRow.modelData.accent
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(1 * root.uiScale)

                                    Text {
                                        Layout.fillWidth: true
                                        text: capRow.modelData.title
                                        color: capRow.modelData.accent
                                        elide: Text.ElideRight
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                            bold: true
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: capRow.modelData.apps
                                        color: Theme.fg
                                        elide: Text.ElideRight
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                        }
                                    }
                                }

                                Rectangle {
                                    visible: capRow.modelData.kind === "mic"
                                    implicitHeight: Math.round(26 * root.uiScale)
                                    implicitWidth: micMuteLbl.implicitWidth + Math.round(14 * root.uiScale)
                                    radius: Math.round(5 * root.uiScale)
                                    color: micMuteHover.hovered ? Theme.muted : Theme.surface

                                    Text {
                                        id: micMuteLbl
                                        anchors.centerIn: parent
                                        text: Privacy.micMuted ? "Unmute" : "Mute"
                                        color: Privacy.micMuted ? Theme.green : Theme.red
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                            bold: true
                                        }
                                    }

                                    HoverHandler {
                                        id: micMuteHover
                                        cursorShape: Qt.PointingHandCursor
                                    }

                                    TapHandler {
                                        acceptedButtons: Qt.LeftButton
                                        onTapped: Privacy.toggleMicMute()
                                    }
                                }
                            }
                        }
                    }

                    // Stream Shield summary header (click to expand monitor picker when idle)
                    Item {
                        visible: Config.streamShield.enabled
                        Layout.fillWidth: true
                        implicitHeight: shieldHeaderRow.implicitHeight + Math.round(4 * root.uiScale)

                        HoverHandler {
                            cursorShape: Qt.PointingHandCursor
                        }

                        TapHandler {
                            acceptedButtons: Qt.LeftButton
                            onTapped: root.shieldExpanded = !root.shieldExpanded
                        }

                        RowLayout {
                            id: shieldHeaderRow
                            anchors {
                                left: parent.left
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                                leftMargin: Math.round(4 * root.uiScale)
                                rightMargin: Math.round(4 * root.uiScale)
                            }
                            spacing: Math.round(8 * root.uiScale)

                            Text {
                                text: "󰗹"
                                color: StreamShield.active ? Theme.accent : Theme.muted
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: StreamShield.shieldedCount > 0
                                    ? ("Stream Shield · " + StreamShield.shieldedCount + " hidden")
                                    : ("Stream Shield · " + StreamShield.targetMonitorsSummary)
                                color: StreamShield.active ? Theme.accent : Theme.fg
                                elide: Text.ElideRight
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                    bold: StreamShield.active
                                }
                            }

                            Text {
                                text: root.showShieldDetails ? "▴" : "▾"
                                color: Theme.muted
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                    bold: true
                                }
                            }
                        }
                    }

                    // Monitor selector chips (shown when expanded or while streaming/armed)
                    Flow {
                        visible: Config.streamShield.enabled && root.showShieldDetails
                        Layout.fillWidth: true
                        Layout.leftMargin: Math.round(4 * root.uiScale)
                        Layout.rightMargin: Math.round(4 * root.uiScale)
                        spacing: Math.round(6 * root.uiScale)

                        Repeater {
                            model: Workspaces.sortedMonitors()

                            Rectangle {
                                id: monChip
                                required property var modelData
                                readonly property string monName: modelData ? modelData.name : ""
                                readonly property bool pinned: StreamShield.isMonitorExplicitlyPinned(monName)
                                readonly property bool targeted: StreamShield.isMonitorTargeted(monName)

                                implicitHeight: Math.round(26 * root.uiScale)
                                implicitWidth: monChipTxt.implicitWidth + Math.round(14 * root.uiScale)
                                radius: Math.round(5 * root.uiScale)
                                color: pinned
                                    ? Theme.accent
                                    : (targeted ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18) : (monHover.hovered ? Theme.muted : Theme.bg))
                                border.width: (!pinned && targeted) ? 1 : 0
                                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55)

                                Text {
                                    id: monChipTxt
                                    anchors.centerIn: parent
                                    text: monChip.monName
                                    color: monChip.pinned ? Theme.bg : (monChip.targeted ? Theme.accent : Theme.fg)
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                        bold: monChip.pinned || monChip.targeted
                                    }
                                }

                                HoverHandler {
                                    id: monHover
                                    cursorShape: Qt.PointingHandCursor
                                }

                                TapHandler {
                                    acceptedButtons: Qt.LeftButton
                                    onTapped: StreamShield.toggleMonitor(monChip.monName)
                                }
                            }
                        }

                        Rectangle {
                            visible: StreamShield.pinnedMonitors.length > 0
                            implicitHeight: Math.round(26 * root.uiScale)
                            implicitWidth: resetAutoTxt.implicitWidth + Math.round(12 * root.uiScale)
                            radius: Math.round(5 * root.uiScale)
                            color: resetAutoHover.hovered ? Theme.muted : Theme.bg

                            Text {
                                id: resetAutoTxt
                                anchors.centerIn: parent
                                text: "Reset"
                                color: Theme.muted
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                }
                            }

                            HoverHandler {
                                id: resetAutoHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            TapHandler {
                                acceptedButtons: Qt.LeftButton
                                onTapped: StreamShield.clearPinnedMonitors()
                            }
                        }
                    }

                    // Active shielded windows list
                    Repeater {
                        model: (Config.streamShield.enabled && root.showShieldDetails) ? StreamShield.shieldedWindows : []

                        RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.leftMargin: Math.round(4 * root.uiScale)
                            spacing: Math.round(6 * root.uiScale)

                            Text {
                                text: "•"
                                color: Theme.accent
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                    bold: true
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.ruleName + " (" + modelData.monitorName + ")"
                                color: Theme.fg
                                elide: Text.ElideRight
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                }
                            }
                        }
                    }
                }
            }

            // --- 5. Notifications Header + Scrollable Feed ---
            RowLayout {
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

            // --- 6. Always-visible Calendar anchored at bottom ---
            CalendarWidget {
                id: calendarWidget
                Layout.fillWidth: true
                uiScale: root.uiScale
            }

            // --- 7. Keyboard hint footer ---
            Text {
                Layout.fillWidth: true
                text: "j/k nav · d dismiss · r peek · b blur · m dnd · s shield · [/] month · q close"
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
