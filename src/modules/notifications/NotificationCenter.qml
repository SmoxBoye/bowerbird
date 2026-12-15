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
    property bool grabbingFocus: false
    property int selectedIndex: 0

    readonly property string monitorName: activeScreen ? activeScreen.name : ""
    readonly property real uiScale: Theme.scaleForScreen(activeScreen, monitorName)
    readonly property bool isBottomBar: Config.bar.position === "bottom"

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
        activeScreen = pickFocusedScreen();
        selectedIndex = 0;
        listFlick.contentY = 0;
        Notifications.markAllRead();
        grabbingFocus = true;
        shown = true;
        releaseFocusGrabTimer.restart();
        keyTarget.forceActiveFocus();
        Qt.callLater(() => keyTarget.forceActiveFocus());
    }

    function close() {
        releaseFocusGrabTimer.stop();
        grabbingFocus = false;
        ShellState.notificationReplyFocused = false;
        ShellState.notificationsOpen = false;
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
        id: releaseFocusGrabTimer
        interval: 60
        repeat: false
        onTriggered: root.grabbingFocus = false
    }

    visible: shown
    screen: activeScreen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: !shown
        ? WlrKeyboardFocus.None
        : (grabbingFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)
    WlrLayershell.namespace: "bowerbird-notification-center"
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
            else {
                releaseFocusGrabTimer.stop();
                root.grabbingFocus = false;
                ShellState.notificationReplyFocused = false;
                root.shown = false;
            }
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

    // Dim backdrop — click outside panel to close
    Rectangle {
        anchors.fill: parent
        color: "#590f1018"

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    // Keyboard navigation controller
    Item {
        id: keyTarget
        anchors.fill: parent
        focus: root.shown && !ShellState.notificationReplyFocused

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
            if (key === Qt.Key_C && (event.modifiers & Qt.ShiftModifier)) {
                Notifications.clearAll();
                event.accepted = true;
                return;
            }
        }
    }

    // Floating right-side Notification Center panel
    Rectangle {
        id: panel
        anchors {
            right: parent.right
            top: parent.top
            bottom: parent.bottom
            rightMargin: Math.round(14 * root.uiScale)
            topMargin: Math.round((root.isBottomBar ? 14 : (Theme.barHeight + 12)) * root.uiScale)
            bottomMargin: Math.round((root.isBottomBar ? (Theme.barHeight + 12) : 14) * root.uiScale)
        }
        width: Math.round(Config.notifications.centerWidth * root.uiScale)
        color: Theme.bg
        radius: Math.round((Theme.radius + 4) * root.uiScale)
        border.width: 1
        border.color: Notifications.privacyBlurActive ? Theme.red : Theme.muted

        Behavior on border.color {
            ColorAnimation { duration: Theme.animFast }
        }

        // Absorb clicks inside the panel so they don't dismiss via scrim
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
                margins: Math.round(14 * root.uiScale)
            }
            spacing: Math.round(10 * root.uiScale)

            // --- Header: Title + count + Clear All ---
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(8 * root.uiScale)

                Text {
                    text: Notifications.dnd ? "󰂛" : "󰂚"
                    color: Notifications.dnd ? Theme.yellow : Theme.accent
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 4) * root.uiScale)
                    }
                }

                Text {
                    text: "Notifications"
                    color: Theme.blue
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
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
                    implicitWidth: clearRow.implicitWidth + Math.round(16 * root.uiScale)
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

            // --- Quick toggles row: Do Not Disturb + Stream Privacy Blur ---
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(8 * root.uiScale)

                // Do Not Disturb toggle
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(38 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: Notifications.dnd
                        ? Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.16)
                        : (dndHover.hovered ? Theme.muted : Theme.surface)
                    border.width: Notifications.dnd ? 1 : 0
                    border.color: Theme.yellow

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: Math.round(7 * root.uiScale)

                        Text {
                            text: Notifications.dnd ? "󰂛" : "󰂚"
                            color: Notifications.dnd ? Theme.yellow : Theme.muted
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                            }
                        }

                        Text {
                            text: Notifications.dnd ? "DND On" : "Do Not Disturb"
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

                // Stream / Privacy Blur toggle
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(38 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: Notifications.privacyBlurActive
                        ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.16)
                        : (blurHover.hovered ? Theme.muted : Theme.surface)
                    border.width: Notifications.privacyBlurActive ? 1 : 0
                    border.color: Theme.red

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: Math.round(7 * root.uiScale)

                        Text {
                            text: Notifications.privacyBlurActive ? "󰗹" : "󰈈"
                            color: Notifications.privacyBlurActive ? Theme.red : Theme.muted
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                            }
                        }

                        Text {
                            text: Notifications.streamDetected
                                ? "Stream Blur (Auto)"
                                : (Notifications.manualPrivacyBlur ? "Privacy Blur On" : "Privacy Blur")
                            color: Notifications.privacyBlurActive ? Theme.red : Theme.fg
                            elide: Text.ElideRight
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
            }

            // Live stream-detection status strip
            Rectangle {
                visible: Notifications.streamDetected
                Layout.fillWidth: true
                implicitHeight: streamRow.implicitHeight + Math.round(12 * root.uiScale)
                radius: Math.round(Theme.radius * root.uiScale)
                color: Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.12)
                border.width: 1
                border.color: Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.45)

                RowLayout {
                    id: streamRow
                    anchors {
                        fill: parent
                        leftMargin: Math.round(10 * root.uiScale)
                        rightMargin: Math.round(10 * root.uiScale)
                        topMargin: Math.round(6 * root.uiScale)
                        bottomMargin: Math.round(6 * root.uiScale)
                    }
                    spacing: Math.round(8 * root.uiScale)

                    Text {
                        text: "󰍹"
                        color: Theme.red
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: Notifications.privacyBlurActive
                            ? (Notifications.privacyBlurReason + " — content auto-blurred")
                            : (Notifications.privacyBlurReason + " — blur disabled in config")
                        color: Theme.fg
                        wrapMode: Text.Wrap
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        }
                    }
                }
            }

            // Subtle divider
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.muted
                opacity: 0.45
            }

            // --- Scrollable notification history or empty state ---
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // Empty state
                ColumnLayout {
                    visible: entriesModel.values.length === 0
                    anchors.centerIn: parent
                    spacing: Math.round(8 * root.uiScale)

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Notifications.dnd ? "󰂛" : "󰂚"
                        color: Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 20) * root.uiScale)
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

            // --- Keyboard hint footer ---
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.muted
                opacity: 0.35
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(10 * root.uiScale)

                Text {
                    Layout.fillWidth: true
                    text: "j/k move · d dismiss · r peek · b blur · m dnd · C clear · q close"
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
}
