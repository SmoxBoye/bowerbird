import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Networking as QsNet
import Quickshell.Bluetooth
import qs.config
import qs.services

PanelWindow {
    id: root

    property ShellScreen activeScreen: ShellState.pickFocusedScreen()
    property bool shown: false
    property bool grabbingFocus: false

    property string currentTab: "wifi"
    property int selectedIndex: 0
    property var passwordTarget: null
    property bool showPassword: false

    readonly property string monitorName: activeScreen ? activeScreen.name : ""
    readonly property real uiScale: Theme.scaleForScreen(activeScreen, monitorName)

    readonly property var availableTabs: {
        const tabs = [];
        if (Network.hasWifi || Network.hasWired)
            tabs.push({ id: "wifi", label: "Wi-Fi", icon: "󰤨" });
        if (Network.hasBluetooth)
            tabs.push({ id: "bluetooth", label: "Bluetooth", icon: "󰂯" });
        if (Network.hasVpnSection)
            tabs.push({ id: "vpn", label: "VPN", icon: "󰖂" });
        if (tabs.length === 0)
            tabs.push({ id: "wifi", label: "Network", icon: "󰤨" });
        return tabs;
    }

    readonly property var wifiList: (shown && currentTab === "wifi") ? Network.sortedWifiNetworks() : []
    readonly property var btList: (shown && currentTab === "bluetooth") ? Network.sortedBluetoothDevices(Network.bluetoothDiscovering) : []
    readonly property var vpnList: (shown && currentTab === "vpn") ? Network.vpnConnections : []

    readonly property int activeListCount: {
        if (currentTab === "wifi") return wifiList.length;
        if (currentTab === "bluetooth") return btList.length;
        if (currentTab === "vpn") return vpnList.length;
        return 0;
    }

    function _resolveInitialTab(requested) {
        const tabs = availableTabs;
        if (requested) {
            for (let i = 0; i < tabs.length; i++) {
                if (tabs[i].id === requested)
                    return requested;
            }
        }
        return tabs.length > 0 ? tabs[0].id : "wifi";
    }

    function switchTab(tabId) {
        const next = _resolveInitialTab(tabId);
        if (currentTab === next)
            return;
        cancelPassword();
        if (currentTab === "bluetooth")
            Network.setBluetoothDiscovery(false);
        if (currentTab === "wifi")
            Network.setWifiScan(false);
        currentTab = next;
        ShellState.networkTab = next;
        selectedIndex = 0;
        listFlick.contentY = 0;
        if (next === "wifi" && Network.wifiEnabled)
            Network.setWifiScan(true);
        if (next === "vpn")
            Network.refreshVpn();
    }

    function cycleTab(delta) {
        const tabs = availableTabs;
        if (tabs.length <= 1)
            return;
        let idx = 0;
        for (let i = 0; i < tabs.length; i++) {
            if (tabs[i].id === currentTab) {
                idx = i;
                break;
            }
        }
        const nextIdx = (idx + delta + tabs.length) % tabs.length;
        switchTab(tabs[nextIdx].id);
    }

    function open() {
        activeScreen = ShellState.pickFocusedScreen();
        cancelPassword();
        Network.clearWifiError();
        currentTab = _resolveInitialTab(ShellState.networkTab);
        ShellState.networkTab = currentTab;
        selectedIndex = 0;
        listFlick.contentY = 0;
        grabbingFocus = true;
        shown = true;
        releaseFocusGrabTimer.restart();
        if (currentTab === "wifi" && Network.wifiEnabled)
            Network.setWifiScan(true);
        Network.refreshVpn();
        keyTarget.forceActiveFocus();
        Qt.callLater(() => keyTarget.forceActiveFocus());
    }

    function close() {
        releaseFocusGrabTimer.stop();
        grabbingFocus = false;
        cancelPassword();
        Network.stopAllScanning();
        if (ShellState.networkOpen)
            ShellState.networkOpen = false;
        shown = false;
    }

    function promptPassword(net) {
        passwordTarget = net;
        showPassword = false;
        passwordInput.text = "";
        Network.clearWifiError();
        passwordInput.forceActiveFocus();
        Qt.callLater(() => passwordInput.forceActiveFocus());
    }

    function cancelPassword() {
        passwordTarget = null;
        showPassword = false;
        if (passwordInput)
            passwordInput.text = "";
        if (shown)
            keyTarget.forceActiveFocus();
    }

    function submitPassword() {
        if (!passwordTarget)
            return;
        const psk = passwordInput.text;
        if (!psk || psk.length === 0)
            return;
        const target = passwordTarget;
        passwordTarget = null;
        showPassword = false;
        passwordInput.text = "";
        Network.connectWifiWithPassword(target, psk);
        keyTarget.forceActiveFocus();
    }

    function activateWifiRow(net) {
        if (!net)
            return;
        if (net.connected || net.state === QsNet.ConnectionState.Connecting) {
            Network.disconnectWifi(net);
        } else if (Network.wifiNeedsPassword(net)) {
            promptPassword(net);
        } else {
            Network.connectWifi(net);
        }
    }

    function activateSelectedRow() {
        if (activeListCount <= 0)
            return;
        const idx = Math.max(0, Math.min(selectedIndex, activeListCount - 1));
        if (currentTab === "wifi") {
            activateWifiRow(wifiList[idx]);
        } else if (currentTab === "bluetooth") {
            Network.connectOrPairBluetooth(btList[idx]);
        } else if (currentTab === "vpn") {
            const c = vpnList[idx];
            if (c.active)
                Network.disconnectVpn(c);
            else if (!c.isWifiman)
                Network.connectVpn(c);
        }
    }

    function moveSelection(delta) {
        if (activeListCount <= 0)
            return;
        selectedIndex = (selectedIndex + delta + activeListCount) % activeListCount;
        const rowH = Math.round(52 * uiScale);
        const top = selectedIndex * rowH;
        const bottom = top + rowH;
        if (top < listFlick.contentY)
            listFlick.contentY = Math.max(0, top);
        else if (bottom > listFlick.contentY + listFlick.height)
            listFlick.contentY = Math.min(Math.max(0, listFlick.contentHeight - listFlick.height), bottom - listFlick.height);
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
        : ((grabbingFocus || passwordTarget !== null) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)
    WlrLayershell.namespace: "bowerbird-network"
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
        function onNetworkOpenChanged() {
            if (ShellState.networkOpen)
                root.open();
            else
                root.close();
        }
        function onNetworkTabChanged() {
            if (root.shown && ShellState.networkTab && ShellState.networkTab !== root.currentTab)
                root.switchTab(ShellState.networkTab);
        }
    }

    Item {
        id: keyTarget
        anchors.fill: parent
        focus: root.shown && root.passwordTarget === null

        Keys.onPressed: event => {
            if (root.passwordTarget !== null)
                return;

            if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q) {
                root.close();
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Tab) {
                root.cycleTab((event.modifiers & Qt.ShiftModifier) ? -1 : 1);
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Backtab) {
                root.cycleTab(-1);
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_H || event.key === Qt.Key_Left) {
                root.cycleTab(-1);
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_L || event.key === Qt.Key_Right) {
                root.cycleTab(1);
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_J || event.key === Qt.Key_Down) {
                root.moveSelection(1);
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_K || event.key === Qt.Key_Up) {
                root.moveSelection(-1);
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                root.activateSelectedRow();
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_R) {
                if (root.currentTab === "wifi")
                    Network.setWifiScan(!Network.wifiScanning);
                else if (root.currentTab === "bluetooth")
                    Network.setBluetoothDiscovery(!Network.bluetoothDiscovering);
                else if (root.currentTab === "vpn")
                    Network.refreshVpn();
                event.accepted = true;
                return;
            }
        }
    }

    // Dim backdrop; click outside to dismiss
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.35)

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    // Centered Tokyo Night Connectivity Card
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width - Math.round(32 * root.uiScale), Math.round(Config.network.overlayWidth * root.uiScale))
        height: Math.min(parent.height - Math.round(56 * root.uiScale), cardCol.implicitHeight + Math.round(28 * root.uiScale))
        color: Theme.bg
        radius: Math.round((Theme.radius + 4) * root.uiScale)
        border.width: 1
        border.color: Theme.muted

        readonly property int maxListHeight: Math.max(
            Math.round(180 * root.uiScale),
            parent.height - Math.round(250 * root.uiScale)
        )

        MouseArea {
            anchors.fill: parent
            onClicked: {
                if (root.passwordTarget === null)
                    keyTarget.forceActiveFocus();
            }
        }

        ColumnLayout {
            id: cardCol
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: Math.round(14 * root.uiScale)
            }
            spacing: Math.round(10 * root.uiScale)

            // --- Header: Tabs + Close hint ---
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(8 * root.uiScale)

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(36 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: Theme.surface

                    RowLayout {
                        anchors {
                            fill: parent
                            margins: Math.round(3 * root.uiScale)
                        }
                        spacing: Math.round(4 * root.uiScale)

                        Repeater {
                            model: root.availableTabs

                            Rectangle {
                                id: tabBtn
                                required property var modelData
                                readonly property bool active: root.currentTab === modelData.id
                                readonly property color tabAccent: modelData.id === "bluetooth"
                                    ? Theme.accent
                                    : (modelData.id === "vpn" ? Theme.green : Theme.blue)

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: Math.max(4, Math.round((Theme.radius - 2) * root.uiScale))
                                color: active
                                    ? Qt.rgba(tabAccent.r, tabAccent.g, tabAccent.b, 0.18)
                                    : (tabHover.hovered ? Theme.muted : "transparent")
                                border.width: active ? 1 : 0
                                border.color: tabAccent

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: Math.round(6 * root.uiScale)

                                    Text {
                                        text: tabBtn.modelData.icon
                                        color: tabBtn.active ? tabBtn.tabAccent : Theme.muted
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                        }
                                    }

                                    Text {
                                        text: tabBtn.modelData.label
                                        color: tabBtn.active ? tabBtn.tabAccent : Theme.fg
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                            bold: tabBtn.active
                                        }
                                    }
                                }

                                HoverHandler {
                                    id: tabHover
                                    cursorShape: Qt.PointingHandCursor
                                }

                                TapHandler {
                                    acceptedButtons: Qt.LeftButton
                                    onTapped: root.switchTab(tabBtn.modelData.id)
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    implicitWidth: Math.round(34 * root.uiScale)
                    implicitHeight: Math.round(36 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: closeHover.hovered ? Theme.surface : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "󰅖"
                        color: closeHover.hovered ? Theme.fg : Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                        }
                    }

                    HoverHandler {
                        id: closeHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: root.close()
                    }
                }
            }

            // --- Tab Action Bar ---
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(8 * root.uiScale)

                // Wi-Fi action controls
                Rectangle {
                    visible: root.currentTab === "wifi" && Network.hasWifi
                    implicitHeight: Math.round(32 * root.uiScale)
                    implicitWidth: wifiToggleRow.implicitWidth + Math.round(20 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: Network.wifiEnabled
                        ? Qt.rgba(Theme.blue.r, Theme.blue.g, Theme.blue.b, 0.16)
                        : (wifiPowerHover.hovered ? Theme.muted : Theme.surface)
                    border.width: Network.wifiEnabled ? 1 : 0
                    border.color: Theme.blue

                    RowLayout {
                        id: wifiToggleRow
                        anchors.centerIn: parent
                        spacing: Math.round(6 * root.uiScale)

                        Text {
                            text: Network.wifiEnabled ? "󰤨" : "󰤮"
                            color: Network.wifiEnabled ? Theme.blue : Theme.muted
                            font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * root.uiScale) }
                        }

                        Text {
                            text: Network.wifiEnabled ? "Wi-Fi On" : "Wi-Fi Off"
                            color: Network.wifiEnabled ? Theme.blue : Theme.fg
                            font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale); bold: true }
                        }
                    }

                    HoverHandler { id: wifiPowerHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { acceptedButtons: Qt.LeftButton; onTapped: Network.toggleWifi() }
                }

                Rectangle {
                    visible: root.currentTab === "wifi" && Network.hasWifi && Network.wifiEnabled
                    implicitHeight: Math.round(32 * root.uiScale)
                    implicitWidth: wifiScanRow.implicitWidth + Math.round(20 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: Network.wifiScanning
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                        : (wifiScanHover.hovered ? Theme.muted : Theme.surface)
                    border.width: Network.wifiScanning ? 1 : 0
                    border.color: Theme.accent

                    RowLayout {
                        id: wifiScanRow
                        anchors.centerIn: parent
                        spacing: Math.round(6 * root.uiScale)

                        Text {
                            text: "󰑐"
                            color: Network.wifiScanning ? Theme.accent : Theme.fg
                            font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * root.uiScale) }
                        }

                        Text {
                            text: Network.wifiScanning ? "Scanning…" : "Scan"
                            color: Network.wifiScanning ? Theme.accent : Theme.fg
                            font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale); bold: true }
                        }
                    }

                    HoverHandler { id: wifiScanHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { acceptedButtons: Qt.LeftButton; onTapped: Network.setWifiScan(!Network.wifiScanning) }
                }

                // Ethernet status badge on Wi-Fi tab
                Rectangle {
                    visible: root.currentTab === "wifi" && Network.wiredConnected
                    implicitHeight: Math.round(32 * root.uiScale)
                    implicitWidth: ethRow.implicitWidth + Math.round(18 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.14)
                    border.width: 1
                    border.color: Theme.green

                    RowLayout {
                        id: ethRow
                        anchors.centerIn: parent
                        spacing: Math.round(6 * root.uiScale)
                        Text {
                            text: "󰈀"
                            color: Theme.green
                            font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * root.uiScale) }
                        }
                        Text {
                            text: Network.wiredLinkSpeed > 0 ? ("Ethernet · " + Network.wiredLinkSpeed + "M") : "Ethernet"
                            color: Theme.green
                            font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale); bold: true }
                        }
                    }
                }

                // Bluetooth action controls
                Rectangle {
                    visible: root.currentTab === "bluetooth" && Network.hasBluetooth
                    implicitHeight: Math.round(32 * root.uiScale)
                    implicitWidth: btToggleRow.implicitWidth + Math.round(20 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: Network.bluetoothEnabled
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                        : (btPowerHover.hovered ? Theme.muted : Theme.surface)
                    border.width: Network.bluetoothEnabled ? 1 : 0
                    border.color: Theme.accent

                    RowLayout {
                        id: btToggleRow
                        anchors.centerIn: parent
                        spacing: Math.round(6 * root.uiScale)

                        Text {
                            text: Network.bluetoothEnabled ? "󰂯" : "󰂲"
                            color: Network.bluetoothEnabled ? Theme.accent : Theme.muted
                            font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * root.uiScale) }
                        }

                        Text {
                            text: Network.bluetoothEnabled ? "Bluetooth On" : "Bluetooth Off"
                            color: Network.bluetoothEnabled ? Theme.accent : Theme.fg
                            font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale); bold: true }
                        }
                    }

                    HoverHandler { id: btPowerHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { acceptedButtons: Qt.LeftButton; onTapped: Network.toggleBluetooth() }
                }

                Rectangle {
                    visible: root.currentTab === "bluetooth" && Network.bluetoothEnabled
                    implicitHeight: Math.round(32 * root.uiScale)
                    implicitWidth: btScanRow.implicitWidth + Math.round(20 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: Network.bluetoothDiscovering
                        ? Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.16)
                        : (btScanHover.hovered ? Theme.muted : Theme.surface)
                    border.width: Network.bluetoothDiscovering ? 1 : 0
                    border.color: Theme.yellow

                    RowLayout {
                        id: btScanRow
                        anchors.centerIn: parent
                        spacing: Math.round(6 * root.uiScale)

                        Text {
                            text: "󰂰"
                            color: Network.bluetoothDiscovering ? Theme.yellow : Theme.fg
                            font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * root.uiScale) }
                        }

                        Text {
                            text: Network.bluetoothDiscovering ? "Scanning…" : "Scan Devices"
                            color: Network.bluetoothDiscovering ? Theme.yellow : Theme.fg
                            font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale); bold: true }
                        }
                    }

                    HoverHandler { id: btScanHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: Network.setBluetoothDiscovery(!Network.bluetoothDiscovering)
                    }
                }

                // VPN action controls
                Rectangle {
                    visible: root.currentTab === "vpn"
                    implicitHeight: Math.round(32 * root.uiScale)
                    implicitWidth: vpnRefreshRow.implicitWidth + Math.round(20 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: vpnRefreshHover.hovered ? Theme.muted : Theme.surface

                    RowLayout {
                        id: vpnRefreshRow
                        anchors.centerIn: parent
                        spacing: Math.round(6 * root.uiScale)

                        Text {
                            text: "󰑐"
                            color: Theme.fg
                            font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * root.uiScale) }
                        }

                        Text {
                            text: Network.vpnBusy ? "Working…" : "Refresh"
                            color: Theme.fg
                            font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale); bold: true }
                        }
                    }

                    HoverHandler { id: vpnRefreshHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { acceptedButtons: Qt.LeftButton; onTapped: Network.refreshVpn() }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: "Tab · j/k · Enter · r · Esc"
                    color: Theme.muted
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                    }
                }
            }

            // --- Inline Wi-Fi Password Prompt ---
            Rectangle {
                visible: root.currentTab === "wifi" && root.passwordTarget !== null
                Layout.fillWidth: true
                implicitHeight: passCol.implicitHeight + Math.round(16 * root.uiScale)
                radius: Math.round(Theme.radius * root.uiScale)
                color: Theme.surface
                border.width: 1
                border.color: Theme.blue

                ColumnLayout {
                    id: passCol
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: Math.round(8 * root.uiScale)
                    }
                    spacing: Math.round(8 * root.uiScale)

                    Text {
                        Layout.fillWidth: true
                        text: root.passwordTarget
                            ? ("Password for \"" + root.passwordTarget.name + "\"")
                            : ""
                        color: Theme.blue
                        elide: Text.ElideRight
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                            bold: true
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(6 * root.uiScale)

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Math.round(34 * root.uiScale)
                            radius: Math.round((Theme.radius - 2) * root.uiScale)
                            color: Theme.bg
                            border.width: 1
                            border.color: passwordInput.activeFocus ? Theme.accent : Theme.muted

                            RowLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: Math.round(10 * root.uiScale)
                                    rightMargin: Math.round(8 * root.uiScale)
                                }
                                spacing: Math.round(6 * root.uiScale)

                                TextInput {
                                    id: passwordInput
                                    Layout.fillWidth: true
                                    color: Theme.fg
                                    selectionColor: Theme.accent
                                    selectedTextColor: Theme.bg
                                    echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                                    clip: true
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                    }

                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        visible: passwordInput.text.length === 0
                                        text: "Enter Wi-Fi passphrase…"
                                        color: Theme.muted
                                        font: passwordInput.font
                                    }

                                    Keys.onReturnPressed: root.submitPassword()
                                    Keys.onEnterPressed: root.submitPassword()
                                    Keys.onEscapePressed: root.cancelPassword()
                                }

                                Text {
                                    text: root.showPassword ? "󰈉" : "󰈈"
                                    color: showPassHover.hovered ? Theme.fg : Theme.muted
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                    }
                                    HoverHandler { id: showPassHover; cursorShape: Qt.PointingHandCursor }
                                    TapHandler {
                                        acceptedButtons: Qt.LeftButton
                                        onTapped: root.showPassword = !root.showPassword
                                    }
                                }
                            }
                        }

                        Rectangle {
                            implicitHeight: Math.round(34 * root.uiScale)
                            implicitWidth: connectBtnLbl.implicitWidth + Math.round(18 * root.uiScale)
                            radius: Math.round((Theme.radius - 2) * root.uiScale)
                            color: passwordInput.text.length > 0 ? Theme.accent : Theme.muted

                            Text {
                                id: connectBtnLbl
                                anchors.centerIn: parent
                                text: "Connect"
                                color: Theme.bg
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                    bold: true
                                }
                            }

                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                            TapHandler {
                                acceptedButtons: Qt.LeftButton
                                onTapped: root.submitPassword()
                            }
                        }

                        Rectangle {
                            implicitHeight: Math.round(34 * root.uiScale)
                            implicitWidth: cancelBtnLbl.implicitWidth + Math.round(16 * root.uiScale)
                            radius: Math.round((Theme.radius - 2) * root.uiScale)
                            color: cancelHover.hovered ? Theme.muted : Theme.bg

                            Text {
                                id: cancelBtnLbl
                                anchors.centerIn: parent
                                text: "Cancel"
                                color: Theme.fg
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                }
                            }

                            HoverHandler { id: cancelHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler {
                                acceptedButtons: Qt.LeftButton
                                onTapped: root.cancelPassword()
                            }
                        }
                    }
                }
            }

            // --- Error Banner (Wi-Fi or VPN) ---
            Rectangle {
                readonly property string activeErr: root.currentTab === "wifi"
                    ? Network.wifiError
                    : (root.currentTab === "vpn" ? Network.vpnError : "")
                visible: activeErr.length > 0
                Layout.fillWidth: true
                implicitHeight: errRow.implicitHeight + Math.round(12 * root.uiScale)
                radius: Math.round(Theme.radius * root.uiScale)
                color: Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.16)
                border.width: 1
                border.color: Theme.red

                RowLayout {
                    id: errRow
                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                        leftMargin: Math.round(10 * root.uiScale)
                        rightMargin: Math.round(10 * root.uiScale)
                    }
                    spacing: Math.round(8 * root.uiScale)

                    Text {
                        text: "󰀨"
                        color: Theme.red
                        font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * root.uiScale) }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: parent.parent.activeErr
                        color: Theme.red
                        wrapMode: Text.WordWrap
                        font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale); bold: true }
                    }

                    Text {
                        text: "󰅖"
                        color: Theme.red
                        font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale) }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            acceptedButtons: Qt.LeftButton
                            onTapped: {
                                Network.clearWifiError();
                                Network.vpnError = "";
                            }
                        }
                    }
                }
            }

            // --- Scrollable Main List ---
            Flickable {
                id: listFlick
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(listCol.implicitHeight, card.maxListHeight)
                contentWidth: width
                contentHeight: listCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: listCol
                    width: listFlick.width
                    spacing: Math.round(6 * root.uiScale)

                    // ================= WI-FI LIST =================
                    Repeater {
                        model: root.currentTab === "wifi" ? root.wifiList : []

                        Rectangle {
                            id: wifiRow
                            required property var modelData
                            required property int index

                            readonly property bool selected: root.selectedIndex === index
                            readonly property bool isConnecting: modelData.state === QsNet.ConnectionState.Connecting || modelData.stateChanging
                            readonly property bool isSecured: modelData.security !== QsNet.WifiSecurityType.Open
                                && modelData.security !== QsNet.WifiSecurityType.Owe
                                && modelData.security !== QsNet.WifiSecurityType.Unknown

                            Layout.fillWidth: true
                            implicitHeight: Math.round(46 * root.uiScale)
                            radius: Math.round(Theme.radius * root.uiScale)
                            color: modelData.connected
                                ? Qt.rgba(Theme.blue.r, Theme.blue.g, Theme.blue.b, 0.14)
                                : ((wifiRowHover.hovered || selected) ? Theme.surface : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.5))
                            border.width: (modelData.connected || selected) ? 1 : 0
                            border.color: modelData.connected ? Theme.blue : Theme.muted

                            RowLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: Math.round(12 * root.uiScale)
                                    rightMargin: Math.round(10 * root.uiScale)
                                }
                                spacing: Math.round(10 * root.uiScale)

                                Text {
                                    text: Network.wifiSignalIcon(wifiRow.modelData.signalStrength, wifiRow.modelData.connected)
                                    color: wifiRow.modelData.connected ? Theme.blue : Theme.fg
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round((Theme.fontSize + 3) * root.uiScale)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(1 * root.uiScale)

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Math.round(6 * root.uiScale)

                                        Text {
                                            Layout.fillWidth: true
                                            text: wifiRow.modelData.name
                                            color: wifiRow.modelData.connected ? Theme.blue : Theme.fg
                                            elide: Text.ElideRight
                                            font {
                                                family: Theme.fontFamily
                                                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                                bold: wifiRow.modelData.connected
                                            }
                                        }

                                        Text {
                                            visible: wifiRow.isSecured
                                            text: "󰌾"
                                            color: Theme.muted
                                            font {
                                                family: Theme.fontFamily
                                                pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: {
                                            const parts = [];
                                            if (wifiRow.modelData.connected)
                                                parts.push(Network.limitedConnectivity ? "Connected (limited)" : "Connected");
                                            else if (wifiRow.isConnecting)
                                                parts.push("Connecting…");
                                            else if (wifiRow.modelData.known)
                                                parts.push("Saved");
                                            const sec = Network.wifiSecurityLabel(wifiRow.modelData.security);
                                            if (sec)
                                                parts.push(sec);
                                            parts.push(Math.round(wifiRow.modelData.signalStrength * 100) + "%");
                                            return parts.join(" · ");
                                        }
                                        color: wifiRow.modelData.connected ? Theme.green : Theme.muted
                                        elide: Text.ElideRight
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                        }
                                    }
                                }

                                // Forget saved network button
                                Rectangle {
                                    visible: wifiRow.modelData.known
                                    implicitWidth: Math.round(28 * root.uiScale)
                                    implicitHeight: Math.round(28 * root.uiScale)
                                    radius: Math.round(6 * root.uiScale)
                                    color: wifiForgetHover.hovered ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.2) : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰆴"
                                        color: wifiForgetHover.hovered ? Theme.red : Theme.muted
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                        }
                                    }

                                    HoverHandler { id: wifiForgetHover; cursorShape: Qt.PointingHandCursor }
                                    TapHandler {
                                        acceptedButtons: Qt.LeftButton
                                        onTapped: Network.forgetWifi(wifiRow.modelData)
                                    }
                                }

                                // Action pill
                                Rectangle {
                                    implicitHeight: Math.round(28 * root.uiScale)
                                    implicitWidth: wifiActLbl.implicitWidth + Math.round(16 * root.uiScale)
                                    radius: Math.round(6 * root.uiScale)
                                    color: wifiRow.modelData.connected
                                        ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.16)
                                        : Qt.rgba(Theme.blue.r, Theme.blue.g, Theme.blue.b, 0.16)

                                    Text {
                                        id: wifiActLbl
                                        anchors.centerIn: parent
                                        text: wifiRow.modelData.connected
                                            ? "Disconnect"
                                            : (wifiRow.isConnecting ? "…" : "Connect")
                                        color: wifiRow.modelData.connected ? Theme.red : Theme.blue
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                            bold: true
                                        }
                                    }

                                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                                    TapHandler {
                                        acceptedButtons: Qt.LeftButton
                                        onTapped: {
                                            root.selectedIndex = wifiRow.index;
                                            root.activateWifiRow(wifiRow.modelData);
                                        }
                                    }
                                }
                            }

                            HoverHandler {
                                id: wifiRowHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            TapHandler {
                                acceptedButtons: Qt.LeftButton
                                onTapped: {
                                    root.selectedIndex = wifiRow.index;
                                    root.activateWifiRow(wifiRow.modelData);
                                }
                            }
                        }
                    }

                    // Wi-Fi empty state
                    Text {
                        visible: root.currentTab === "wifi" && root.wifiList.length === 0
                        Layout.fillWidth: true
                        Layout.topMargin: Math.round(18 * root.uiScale)
                        Layout.bottomMargin: Math.round(18 * root.uiScale)
                        horizontalAlignment: Text.AlignHCenter
                        text: !Network.hasWifi
                            ? (Network.wiredConnected ? "Wired Ethernet connected (no Wi-Fi adapter)" : "No Wi-Fi adapter detected")
                            : (!Network.wifiEnabled ? "Wi-Fi is turned off" : (Network.wifiScanning ? "Scanning for networks…" : "No Wi-Fi networks found"))
                        color: Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        }
                    }

                    // ================= BLUETOOTH LIST =================
                    Repeater {
                        model: root.currentTab === "bluetooth" ? root.btList : []

                        Rectangle {
                            id: btRow
                            required property var modelData
                            required property int index

                            readonly property bool selected: root.selectedIndex === index
                            readonly property bool isBusy: modelData.pairing
                                || modelData.state === BluetoothDeviceState.Connecting
                                || modelData.state === BluetoothDeviceState.Disconnecting
                            readonly property bool isPaired: modelData.paired || modelData.bonded

                            Layout.fillWidth: true
                            implicitHeight: Math.round(46 * root.uiScale)
                            radius: Math.round(Theme.radius * root.uiScale)
                            color: modelData.connected
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                                : ((btRowHover.hovered || selected) ? Theme.surface : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.5))
                            border.width: (modelData.connected || selected) ? 1 : 0
                            border.color: modelData.connected ? Theme.accent : Theme.muted

                            RowLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: Math.round(12 * root.uiScale)
                                    rightMargin: Math.round(10 * root.uiScale)
                                }
                                spacing: Math.round(10 * root.uiScale)

                                Text {
                                    text: Network.btDeviceIcon(btRow.modelData.icon)
                                    color: btRow.modelData.connected ? Theme.accent : Theme.fg
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round((Theme.fontSize + 3) * root.uiScale)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(1 * root.uiScale)

                                    Text {
                                        Layout.fillWidth: true
                                        text: Network.btDeviceLabel(btRow.modelData)
                                        color: btRow.modelData.connected ? Theme.accent : Theme.fg
                                        elide: Text.ElideRight
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                            bold: btRow.modelData.connected
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: {
                                            const parts = [];
                                            if (btRow.modelData.pairing)
                                                parts.push("Pairing…");
                                            else if (btRow.modelData.state === BluetoothDeviceState.Connecting)
                                                parts.push("Connecting…");
                                            else if (btRow.modelData.state === BluetoothDeviceState.Disconnecting)
                                                parts.push("Disconnecting…");
                                            else if (btRow.modelData.connected)
                                                parts.push("Connected");
                                            else if (btRow.isPaired)
                                                parts.push("Paired");
                                            else
                                                parts.push("Available");

                                            if (btRow.modelData.batteryAvailable) {
                                                const rawBat = btRow.modelData.battery;
                                                const pct = Math.round(rawBat <= 1.0 ? rawBat * 100 : rawBat);
                                                parts.push("󰁹 " + pct + "%");
                                            }
                                            return parts.join(" · ");
                                        }
                                        color: btRow.modelData.connected ? Theme.green : Theme.muted
                                        elide: Text.ElideRight
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                        }
                                    }
                                }

                                // Forget paired device button
                                Rectangle {
                                    visible: btRow.isPaired
                                    implicitWidth: Math.round(28 * root.uiScale)
                                    implicitHeight: Math.round(28 * root.uiScale)
                                    radius: Math.round(6 * root.uiScale)
                                    color: btForgetHover.hovered ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.2) : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰆴"
                                        color: btForgetHover.hovered ? Theme.red : Theme.muted
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                        }
                                    }

                                    HoverHandler { id: btForgetHover; cursorShape: Qt.PointingHandCursor }
                                    TapHandler {
                                        acceptedButtons: Qt.LeftButton
                                        onTapped: Network.forgetBluetooth(btRow.modelData)
                                    }
                                }

                                Rectangle {
                                    implicitHeight: Math.round(28 * root.uiScale)
                                    implicitWidth: btActLbl.implicitWidth + Math.round(16 * root.uiScale)
                                    radius: Math.round(6 * root.uiScale)
                                    color: btRow.modelData.connected
                                        ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.16)
                                        : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)

                                    Text {
                                        id: btActLbl
                                        anchors.centerIn: parent
                                        text: btRow.modelData.connected
                                            ? "Disconnect"
                                            : (btRow.isBusy ? "…" : (btRow.isPaired ? "Connect" : "Pair"))
                                        color: btRow.modelData.connected ? Theme.red : Theme.accent
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                            bold: true
                                        }
                                    }

                                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                                    TapHandler {
                                        acceptedButtons: Qt.LeftButton
                                        onTapped: {
                                            root.selectedIndex = btRow.index;
                                            Network.connectOrPairBluetooth(btRow.modelData);
                                        }
                                    }
                                }
                            }

                            HoverHandler {
                                id: btRowHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            TapHandler {
                                acceptedButtons: Qt.LeftButton
                                onTapped: {
                                    root.selectedIndex = btRow.index;
                                    Network.connectOrPairBluetooth(btRow.modelData);
                                }
                            }
                        }
                    }

                    // Bluetooth empty state
                    Text {
                        visible: root.currentTab === "bluetooth" && root.btList.length === 0
                        Layout.fillWidth: true
                        Layout.topMargin: Math.round(18 * root.uiScale)
                        Layout.bottomMargin: Math.round(18 * root.uiScale)
                        horizontalAlignment: Text.AlignHCenter
                        text: !Network.bluetoothEnabled
                            ? "Bluetooth is turned off"
                            : (Network.bluetoothDiscovering ? "Scanning for nearby devices…" : "No paired devices — press Scan Devices to pair")
                        color: Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        }
                    }

                    // ================= VPN LIST =================
                    Repeater {
                        model: root.currentTab === "vpn" ? root.vpnList : []

                        Rectangle {
                            id: vpnRow
                            required property var modelData
                            required property int index

                            readonly property bool selected: root.selectedIndex === index

                            Layout.fillWidth: true
                            implicitHeight: Math.round(46 * root.uiScale)
                            radius: Math.round(Theme.radius * root.uiScale)
                            color: modelData.active
                                ? Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.14)
                                : ((vpnRowHover.hovered || selected) ? Theme.surface : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.5))
                            border.width: (modelData.active || selected) ? 1 : 0
                            border.color: modelData.active ? Theme.green : Theme.muted

                            RowLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: Math.round(12 * root.uiScale)
                                    rightMargin: Math.round(10 * root.uiScale)
                                }
                                spacing: Math.round(10 * root.uiScale)

                                Text {
                                    text: "󰖂"
                                    color: vpnRow.modelData.active ? Theme.green : Theme.muted
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round((Theme.fontSize + 3) * root.uiScale)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(1 * root.uiScale)

                                    Text {
                                        Layout.fillWidth: true
                                        text: vpnRow.modelData.displayName
                                        color: vpnRow.modelData.active ? Theme.green : Theme.fg
                                        elide: Text.ElideRight
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                            bold: vpnRow.modelData.active
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: (vpnRow.modelData.active ? "Connected" : "Disconnected")
                                            + " · " + (vpnRow.modelData.type === "wireguard" ? "WireGuard" : "VPN")
                                            + (vpnRow.modelData.isWifiman ? " · Managed by WiFiman" : "")
                                        color: vpnRow.modelData.active ? Theme.green : Theme.muted
                                        elide: Text.ElideRight
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                        }
                                    }
                                }

                                Rectangle {
                                    implicitHeight: Math.round(28 * root.uiScale)
                                    implicitWidth: vpnActLbl.implicitWidth + Math.round(16 * root.uiScale)
                                    radius: Math.round(6 * root.uiScale)
                                    color: vpnRow.modelData.active
                                        ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.16)
                                        : Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.16)

                                    Text {
                                        id: vpnActLbl
                                        anchors.centerIn: parent
                                        text: vpnRow.modelData.active ? "Disconnect" : "Connect"
                                        color: vpnRow.modelData.active ? Theme.red : Theme.green
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                            bold: true
                                        }
                                    }

                                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                                    TapHandler {
                                        acceptedButtons: Qt.LeftButton
                                        onTapped: {
                                            root.selectedIndex = vpnRow.index;
                                            if (vpnRow.modelData.active)
                                                Network.disconnectVpn(vpnRow.modelData);
                                            else if (!vpnRow.modelData.isWifiman)
                                                Network.connectVpn(vpnRow.modelData);
                                        }
                                    }
                                }
                            }

                            HoverHandler {
                                id: vpnRowHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            TapHandler {
                                acceptedButtons: Qt.LeftButton
                                onTapped: {
                                    root.selectedIndex = vpnRow.index;
                                    if (vpnRow.modelData.active)
                                        Network.disconnectVpn(vpnRow.modelData);
                                    else if (!vpnRow.modelData.isWifiman)
                                        Network.connectVpn(vpnRow.modelData);
                                }
                            }
                        }
                    }

                    Text {
                        visible: root.currentTab === "vpn" && !Network.hasManagedVpns
                        Layout.fillWidth: true
                        Layout.topMargin: Math.round(6 * root.uiScale)
                        Layout.bottomMargin: Math.round(4 * root.uiScale)
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                        text: "Tip: import a WireGuard .conf into NetworkManager for 1-click toggling without WiFiman"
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
}
