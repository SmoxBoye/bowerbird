import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

WlSessionLockSurface {
    id: surface

    required property var lockAuth
    required property string activeMonitorName

    signal monitorActivated(string name)

    readonly property string monitorName: screen ? screen.name : ""
    readonly property real uiScale: Theme.scaleForScreen(screen, monitorName)
    readonly property bool compactVertical: height > 0 && height < 860
    readonly property bool isPrimarySurface: activeMonitorName === "" || monitorName === activeMonitorName

    property real _lastMouseX: -1
    property real _lastMouseY: -1
    property bool _entered: false

    color: Theme.bg

    SystemClock {
        id: lockClock
        precision: Config.lock.showSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    function focusPrompt() {
        if (isPrimarySurface && passwordInput) {
            passwordInput.forceActiveFocus();
            passwordInput.cursorPosition = passwordInput.text.length;
        }
    }

    Component.onCompleted: {
        passwordInput.text = lockAuth ? lockAuth.password : "";
        Qt.callLater(() => {
            surface._entered = true;
            surface.focusPrompt();
        });
    }

    onIsPrimarySurfaceChanged: {
        if (isPrimarySurface) {
            if (lockAuth && passwordInput.text !== lockAuth.password)
                passwordInput.text = lockAuth.password;
            Qt.callLater(() => surface.focusPrompt());
        }
    }

    Connections {
        target: surface.lockAuth

        function onPasswordChanged() {
            if (!surface.lockAuth)
                return;
            if (passwordInput.text !== surface.lockAuth.password) {
                passwordInput.text = surface.lockAuth.password;
                passwordInput.cursorPosition = passwordInput.text.length;
            }
        }

        function onShakeTokenChanged() {
            if (surface.isPrimarySurface) {
                shakeAnim.restart();
                surface.focusPrompt();
            }
        }

        function onAuthenticatingChanged() {
            if (!surface.lockAuth.authenticating && surface.isPrimarySurface)
                Qt.callLater(() => surface.focusPrompt());
        }
    }

    // =========================================================================
    // 1. Background: Blurred Wallpaper (when configured) or Tokyo Night Gradient
    // =========================================================================
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#12131d" }
            GradientStop { position: 0.55; color: Theme.bg }
            GradientStop { position: 1.0; color: "#1f2335" }
        }

        // Subtle ambient Tokyo Night radial accents (visible when no wallpaper is set)
        Rectangle {
            visible: !wallpaperImg.ready
            width: Math.round(parent.width * 0.65)
            height: width
            radius: width / 2
            x: -Math.round(width * 0.22)
            y: -Math.round(height * 0.35)
            color: Bedtime.active ? Theme.yellow : Theme.accent
            opacity: Bedtime.active ? 0.07 : 0.06
        }

        Rectangle {
            visible: !wallpaperImg.ready
            width: Math.round(parent.width * 0.60)
            height: width
            radius: width / 2
            x: Math.round(parent.width - width * 0.68)
            y: Math.round(parent.height - height * 0.58)
            color: Bedtime.lowHealth ? Theme.red : Theme.blue
            opacity: Bedtime.lowHealth ? 0.08 : 0.06
        }

        Image {
            id: wallpaperImg
            readonly property bool ready: status === Image.Ready && source.toString().length > 0
            anchors.fill: parent
            source: Config.lock.wallpaper ? Config.lock.wallpaper : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: ready && Config.lock.blurStrength <= 0.01
        }

        MultiEffect {
            anchors.fill: parent
            visible: wallpaperImg.ready && Config.lock.blurStrength > 0.01
            source: wallpaperImg
            blurEnabled: true
            blurMax: 48
            blur: Math.max(0, Math.min(1, Config.lock.blurStrength))
            autoPaddingEnabled: false
        }

        // Dim scrim over wallpaper so clock & Tokyo Night cards always pop cleanly
        Rectangle {
            anchors.fill: parent
            visible: wallpaperImg.ready
            color: Theme.bg
            opacity: Math.max(0, Math.min(0.9, Config.lock.dimOpacity))
        }
    }

    // Surface-wide mouse watcher for monitor handoff, re-focus, and grace unlock
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        onEntered: {
            if (!surface.isPrimarySurface)
                surface.monitorActivated(surface.monitorName);
        }

        onPositionChanged: mouse => {
            if (!surface.isPrimarySurface)
                surface.monitorActivated(surface.monitorName);

            if (surface.lockAuth && surface.lockAuth.graceActive) {
                if (surface._lastMouseX < 0) {
                    surface._lastMouseX = mouse.x;
                    surface._lastMouseY = mouse.y;
                } else {
                    const dx = mouse.x - surface._lastMouseX;
                    const dy = mouse.y - surface._lastMouseY;
                    if (dx * dx + dy * dy > 324) // > 18px intentional movement
                        surface.lockAuth.tryGraceUnlock();
                }
            }
        }

        onPressed: {
            if (!surface.isPrimarySurface)
                surface.monitorActivated(surface.monitorName);
            if (surface.lockAuth && surface.lockAuth.tryGraceUnlock())
                return;
            surface.focusPrompt();
        }
    }

    // =========================================================================
    // 2. Top-Right Status Strip (Primary Monitor Only)
    // =========================================================================
    Row {
        visible: surface.isPrimarySurface && Config.lock.showStatusStrip
        anchors {
            top: parent.top
            right: parent.right
            topMargin: Math.round((surface.compactVertical ? 16 : 24) * surface.uiScale)
            rightMargin: Math.round((surface.compactVertical ? 18 : 28) * surface.uiScale)
        }
        spacing: Math.round(8 * surface.uiScale)
        opacity: surface._entered ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }

        // Unread notification count badge (privacy-safe: count only, zero preview)
        Rectangle {
            visible: Config.lock.showNotificationsBadge && Config.modules.notifications && Notifications.unreadCount > 0
            width: notifBadgeRow.implicitWidth + Math.round(24 * surface.uiScale)
            height: Math.round(34 * surface.uiScale)
            radius: Math.round(Theme.radius * surface.uiScale)
            color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.80)
            border.width: 1
            border.color: Notifications.hasUnreadCritical ? Theme.red : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.6)

            Row {
                id: notifBadgeRow
                anchors.centerIn: parent
                spacing: Math.round(7 * surface.uiScale)

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Notifications.dnd ? "󰂛" : "󰂚"
                    color: Notifications.hasUnreadCritical ? Theme.red : (Notifications.dnd ? Theme.yellow : Theme.accent)
                    font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * surface.uiScale) }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Notifications.unreadCount
                    color: Theme.fg
                    font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * surface.uiScale); bold: true }
                }
            }
        }

        // Network / VPN / Bluetooth indicator pill
        Rectangle {
            visible: Network.hasWifi || Network.hasWired || Network.hasBluetooth || Network.vpnActive
            width: netBadgeRow.implicitWidth + Math.round(24 * surface.uiScale)
            height: Math.round(34 * surface.uiScale)
            radius: Math.round(Theme.radius * surface.uiScale)
            color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.80)
            border.width: 1
            border.color: Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.55)

            Row {
                id: netBadgeRow
                anchors.centerIn: parent
                spacing: Math.round(9 * surface.uiScale)

                Text {
                    visible: Network.hasWifi || Network.hasWired
                    anchors.verticalCenter: parent.verticalCenter
                    text: Network.barNetworkIcon
                    color: (Network.wiredConnected || Network.wifiConnected)
                        ? (Network.limitedConnectivity ? Theme.yellow : Theme.blue)
                        : Theme.muted
                    font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * surface.uiScale) }
                }

                Text {
                    visible: Network.vpnActive
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰖂"
                    color: Theme.green
                    font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * surface.uiScale) }
                }

                Text {
                    visible: Network.hasBluetooth && Network.bluetoothConnectedCount > 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰂱"
                    color: Theme.accent
                    font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * surface.uiScale) }
                }
            }
        }

        // Mouse battery pill (shown when connected)
        Rectangle {
            visible: Config.stats.showMouseBattery && Power.hasMouse
            width: mouseBadgeRow.implicitWidth + Math.round(24 * surface.uiScale)
            height: Math.round(34 * surface.uiScale)
            radius: Math.round(Theme.radius * surface.uiScale)
            color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.80)
            border.width: 1
            border.color: Power.mouseLow ? Theme.red : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.55)

            Row {
                id: mouseBadgeRow
                anchors.centerIn: parent
                spacing: Math.round(7 * surface.uiScale)

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰍽"
                    color: Power.mouseLow ? Theme.red : (Power.mouseCharging ? Theme.green : Theme.yellow)
                    font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * surface.uiScale) }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Power.mouseLabel
                    color: Power.mouseLow ? Theme.red : Theme.fg
                    font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * surface.uiScale); bold: true }
                }
            }
        }

        // Headset battery pill (shown when connected)
        Rectangle {
            visible: Config.stats.showHeadsetBattery && Power.hasHeadset && (Power.headsetPercent >= 0 || Power.headsetCharging)
            width: headsetBadgeRow.implicitWidth + Math.round(24 * surface.uiScale)
            height: Math.round(34 * surface.uiScale)
            radius: Math.round(Theme.radius * surface.uiScale)
            color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.80)
            border.width: 1
            border.color: Power.headsetLow ? Theme.red : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.55)

            Row {
                id: headsetBadgeRow
                anchors.centerIn: parent
                spacing: Math.round(7 * surface.uiScale)

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰋋"
                    color: Power.headsetLow ? Theme.red : (Power.headsetCharging ? Theme.green : Theme.yellow)
                    font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * surface.uiScale) }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Power.headsetLabel
                    color: Power.headsetLow ? Theme.red : Theme.fg
                    font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * surface.uiScale); bold: true }
                }
            }
        }

        // Laptop battery pill (shown when present)
        Rectangle {
            visible: Config.stats.showLaptopBattery && Power.hasLaptopBattery
            width: batBadgeRow.implicitWidth + Math.round(24 * surface.uiScale)
            height: Math.round(34 * surface.uiScale)
            radius: Math.round(Theme.radius * surface.uiScale)
            color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.80)
            border.width: 1
            border.color: Power.laptopLow
                ? Theme.red
                : ((Power.laptopCharging || Power.laptopFull) ? Theme.green : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.55))

            Row {
                id: batBadgeRow
                anchors.centerIn: parent
                spacing: Math.round(7 * surface.uiScale)

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Power.laptopIcon
                    color: Power.laptopLow
                        ? Theme.red
                        : ((Power.laptopCharging || Power.laptopFull) ? Theme.green : (Power.laptopPercent <= 35 ? Theme.yellow : Theme.blue))
                    font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * surface.uiScale) }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Power.laptopLabel
                    color: Power.laptopLow ? Theme.red : ((Power.laptopCharging || Power.laptopFull) ? Theme.green : Theme.fg)
                    font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * surface.uiScale); bold: true }
                }
            }
        }
    }

    // =========================================================================
    // 3. Center Column: Hero Clock + Unlock Card + Media Card
    // =========================================================================
    ColumnLayout {
        id: centerCol
        anchors.centerIn: parent
        spacing: Math.round((surface.compactVertical ? 18 : 26) * surface.uiScale)
        opacity: surface._entered ? 1.0 : 0.0

        transform: Translate {
            y: surface._entered ? 0 : Math.round(14 * surface.uiScale)
            Behavior on y {
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }
        }

        Behavior on opacity {
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }

        // --- Hero Clock & Date ---
        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Math.round(4 * surface.uiScale)

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatDateTime(lockClock.date, Config.lock.showSeconds ? "HH:mm:ss" : "HH:mm")
                color: Bedtime.lowHealth ? Theme.red : (Bedtime.active ? Theme.yellow : Theme.blue)
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round((surface.compactVertical ? 68 : 88) * surface.uiScale)
                    bold: true
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatDateTime(lockClock.date, "dddd, dd MMMM")
                    + (Config.bar.showWeekNumber
                        ? ("  ·  " + Config.bar.weekPrefix + ShellState.isoWeekNumber(lockClock.date))
                        : "")
                color: Theme.fg
                opacity: 0.85
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round((surface.compactVertical ? 15 : 17) * surface.uiScale)
                    bold: true
                }
            }
        }

        // --- Unlock Card (Primary Monitor Only) ---
        Item {
            visible: surface.isPrimarySurface
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: Math.round(350 * surface.uiScale)
            implicitHeight: unlockCard.implicitHeight

            Rectangle {
                id: unlockCard
                property real shakeOffset: 0

                width: parent.width
                implicitHeight: unlockCol.implicitHeight + Math.round(28 * surface.uiScale)
                x: shakeOffset
                radius: Math.round((Theme.radius + 6) * surface.uiScale)
                color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.84)
                border.width: 1
                border.color: (surface.lockAuth && surface.lockAuth.isError)
                    ? Theme.red
                    : ((surface.lockAuth && surface.lockAuth.graceActive)
                        ? Theme.green
                        : ((surface.lockAuth && surface.lockAuth.authenticating)
                            ? Theme.accent
                            : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.65)))

                Behavior on border.color {
                    ColorAnimation { duration: Theme.animFast }
                }

                SequentialAnimation {
                    id: shakeAnim
                    NumberAnimation { target: unlockCard; property: "shakeOffset"; to: -12; duration: 45; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: unlockCard; property: "shakeOffset"; to: 12; duration: 60; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: unlockCard; property: "shakeOffset"; to: -8; duration: 55; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: unlockCard; property: "shakeOffset"; to: 8; duration: 55; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: unlockCard; property: "shakeOffset"; to: 0; duration: 45; easing.type: Easing.OutQuad }
                }

                ColumnLayout {
                    id: unlockCol
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: Math.round(14 * surface.uiScale)
                    }
                    spacing: Math.round(10 * surface.uiScale)

                    // User + Keyboard layout header
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(8 * surface.uiScale)

                        Text {
                            text: (surface.lockAuth && surface.lockAuth.graceActive) ? "󰌿" : "󰌾"
                            color: (surface.lockAuth && surface.lockAuth.graceActive) ? Theme.green : Theme.accent
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round((Theme.fontSize + 1) * surface.uiScale)
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: surface.lockAuth ? surface.lockAuth.username : ""
                            color: Theme.fg
                            elide: Text.ElideRight
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSize * surface.uiScale)
                                bold: true
                            }
                        }

                        // Swedish / Japanese layout badge (always auto-switched to SE on lock)
                        Rectangle {
                            visible: KeyboardLayout.available
                            implicitHeight: Math.round(24 * surface.uiScale)
                            implicitWidth: kbLabel.implicitWidth + Math.round(14 * surface.uiScale)
                            radius: Math.round(5 * surface.uiScale)
                            color: KeyboardLayout._rawIsJapanese
                                ? Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.2)
                                : Theme.surface

                            Text {
                                id: kbLabel
                                anchors.centerIn: parent
                                text: KeyboardLayout._rawIsJapanese ? "あ JP" : "SE"
                                color: KeyboardLayout._rawIsJapanese ? Theme.yellow : Theme.muted
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round((Theme.fontSize - 2) * surface.uiScale)
                                    bold: true
                                }
                            }

                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                            TapHandler {
                                acceptedButtons: Qt.LeftButton
                                onTapped: {
                                    KeyboardLayout.setSwedish();
                                    surface.focusPrompt();
                                }
                            }
                        }
                    }

                    // Password input field
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: Math.round(42 * surface.uiScale)
                        radius: Math.round(Theme.radius * surface.uiScale)
                        color: Theme.surface
                        border.width: 1
                        border.color: (surface.lockAuth && surface.lockAuth.isError)
                            ? Theme.red
                            : (passwordInput.activeFocus ? Theme.accent : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.5))

                        RowLayout {
                            anchors {
                                fill: parent
                                leftMargin: Math.round(12 * surface.uiScale)
                                rightMargin: Math.round(6 * surface.uiScale)
                            }
                            spacing: Math.round(8 * surface.uiScale)

                            TextInput {
                                id: passwordInput
                                Layout.fillWidth: true
                                enabled: surface.isPrimarySurface && !(surface.lockAuth && surface.lockAuth.authenticating)
                                focus: surface.isPrimarySurface
                                color: Theme.fg
                                selectionColor: Theme.accent
                                selectedTextColor: Theme.bg
                                echoMode: TextInput.Password
                                passwordCharacter: "•"
                                clip: true
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round((Theme.fontSize + 1) * surface.uiScale)
                                    letterSpacing: Math.round(2 * surface.uiScale)
                                }

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    visible: passwordInput.text.length === 0
                                    text: (surface.lockAuth && surface.lockAuth.authenticating)
                                        ? "Verifying…"
                                        : ((surface.lockAuth && surface.lockAuth.graceActive)
                                            ? ("Grace (" + surface.lockAuth.graceRemainingSec + "s) · press any key")
                                            : "Password…")
                                    color: (surface.lockAuth && surface.lockAuth.graceActive) ? Theme.green : Theme.muted
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round(Theme.fontSize * surface.uiScale)
                                    }
                                }

                                onTextEdited: {
                                    if (surface.lockAuth)
                                        surface.lockAuth.password = text;
                                }

                                Keys.onPressed: event => {
                                    if (surface.lockAuth && surface.lockAuth.graceActive) {
                                        if (surface.lockAuth.tryGraceUnlock()) {
                                            event.accepted = true;
                                            return;
                                        }
                                    }

                                    if (event.key === Qt.Key_CapsLock) {
                                        if (surface.lockAuth)
                                            Qt.callLater(() => surface.lockAuth.refreshCapsLock());
                                        return;
                                    }

                                    if (event.key === Qt.Key_Escape) {
                                        if (surface.lockAuth)
                                            surface.lockAuth.clearInput();
                                        event.accepted = true;
                                        return;
                                    }

                                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                        if (surface.lockAuth)
                                            surface.lockAuth.submit();
                                        event.accepted = true;
                                        return;
                                    }
                                }
                            }

                            // Submit button
                            Rectangle {
                                implicitWidth: Math.round(30 * surface.uiScale)
                                implicitHeight: Math.round(30 * surface.uiScale)
                                radius: Math.round((Theme.radius - 2) * surface.uiScale)
                                color: (surface.lockAuth && surface.lockAuth.authenticating)
                                    ? Theme.muted
                                    : (submitHover.hovered
                                        ? Theme.accent
                                        : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2))

                                Text {
                                    anchors.centerIn: parent
                                    text: (surface.lockAuth && surface.lockAuth.authenticating) ? "󰑐" : "󰁔"
                                    color: submitHover.hovered ? Theme.bg : Theme.accent
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round((Theme.fontSize + 1) * surface.uiScale)
                                        bold: true
                                    }
                                }

                                HoverHandler { id: submitHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler {
                                    acceptedButtons: Qt.LeftButton
                                    onTapped: if (surface.lockAuth) surface.lockAuth.submit()
                                }
                            }
                        }
                    }

                    // Feedback row: Caps Lock warning / PAM status / error message
                    RowLayout {
                        visible: (surface.lockAuth && surface.lockAuth.capsLockOn)
                            || (surface.lockAuth && surface.lockAuth.statusMessage.length > 0)
                        Layout.fillWidth: true
                        spacing: Math.round(8 * surface.uiScale)

                        Text {
                            visible: surface.lockAuth && surface.lockAuth.capsLockOn
                            text: "󰪛 Caps Lock"
                            color: Theme.yellow
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSizeSmall * surface.uiScale)
                                bold: true
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: surface.lockAuth && surface.lockAuth.statusMessage.length > 0
                            text: surface.lockAuth ? surface.lockAuth.statusMessage : ""
                            color: (surface.lockAuth && surface.lockAuth.isError) ? Theme.red : Theme.accent
                            elide: Text.ElideRight
                            horizontalAlignment: (surface.lockAuth && surface.lockAuth.capsLockOn) ? Text.AlignRight : Text.AlignHCenter
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSizeSmall * surface.uiScale)
                                bold: true
                            }
                        }
                    }
                }
            }
        }

        // --- MPRIS Media Card (Primary Monitor Only, auto-hides when idle) ---
        LockMediaCard {
            visible: surface.isPrimarySurface && Config.lock.showMedia && hasMedia
            Layout.alignment: Qt.AlignHCenter
            uiScale: surface.uiScale
        }
    }

    // =========================================================================
    // 4. Bottom-Right Power Bar (Primary Monitor Only)
    // =========================================================================
    LockPowerBar {
        visible: surface.isPrimarySurface && Config.lock.showPowerActions
        anchors {
            bottom: parent.bottom
            right: parent.right
            bottomMargin: Math.round((surface.compactVertical ? 16 : 24) * surface.uiScale)
            rightMargin: Math.round((surface.compactVertical ? 18 : 28) * surface.uiScale)
        }
        uiScale: surface.uiScale
        opacity: surface._entered ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }
    }
}
