import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Networking as QsNet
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

    onActiveListCountChanged: {
        if (activeListCount <= 0)
            selectedIndex = 0;
        else if (selectedIndex >= activeListCount)
            selectedIndex = activeListCount - 1;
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
        switchTab(tabs[(idx + delta + tabs.length) % tabs.length].id);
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
        Qt.callLater(() => {
            if (root.shown)
                keyTarget.forceActiveFocus();
        });
    }

    function close() {
        if (!shown && !ShellState.networkOpen)
            return;
        releaseFocusGrabTimer.stop();
        grabbingFocus = false;
        cancelPassword();
        Network.stopAllScanning();
        shown = false;
        if (ShellState.networkOpen)
            ShellState.networkOpen = false;
    }

    function promptPassword(net) {
        passwordTarget = net;
        Network.clearWifiError();
        passwordBar.focusInput();
    }

    function cancelPassword() {
        passwordTarget = null;
        if (passwordBar)
            passwordBar.clearInput();
        if (shown)
            keyTarget.forceActiveFocus();
    }

    function activateWifiRow(net) {
        if (!net)
            return;
        if (net.connected || net.state === QsNet.ConnectionState.Connecting)
            Network.disconnectWifi(net);
        else if (Network.wifiNeedsPassword(net))
            promptPassword(net);
        else
            Network.connectWifi(net);
    }

    function activateVpnRow(conn) {
        if (!conn)
            return;
        if (conn.active)
            Network.disconnectVpn(conn);
        else if (!conn.isWifiman)
            Network.connectVpn(conn);
    }

    function activateSelectedRow() {
        if (activeListCount <= 0)
            return;
        const idx = Math.max(0, Math.min(selectedIndex, activeListCount - 1));
        if (currentTab === "wifi")
            activateWifiRow(wifiList[idx]);
        else if (currentTab === "bluetooth")
            Network.connectOrPairBluetooth(btList[idx]);
        else if (currentTab === "vpn")
            activateVpnRow(vpnList[idx]);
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

    visible: shown && activeScreen !== null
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

    Component.onCompleted: {
        if (ShellState.networkOpen)
            open();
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
            } else if (event.key === Qt.Key_Tab) {
                root.cycleTab((event.modifiers & Qt.ShiftModifier) ? -1 : 1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Backtab || event.key === Qt.Key_H || event.key === Qt.Key_Left) {
                root.cycleTab(-1);
                event.accepted = true;
            } else if (event.key === Qt.Key_L || event.key === Qt.Key_Right) {
                root.cycleTab(1);
                event.accepted = true;
            } else if (event.key === Qt.Key_J || event.key === Qt.Key_Down) {
                root.moveSelection(1);
                event.accepted = true;
            } else if (event.key === Qt.Key_K || event.key === Qt.Key_Up) {
                root.moveSelection(-1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                root.activateSelectedRow();
                event.accepted = true;
            } else if (event.key === Qt.Key_R) {
                if (root.currentTab === "wifi")
                    Network.setWifiScan(!Network.wifiScanning);
                else if (root.currentTab === "bluetooth")
                    Network.setBluetoothDiscovery(!Network.bluetoothDiscovering);
                else if (root.currentTab === "vpn")
                    Network.refreshVpn();
                event.accepted = true;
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

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width - Math.round(32 * root.uiScale), Math.round(Config.network.overlayWidth * root.uiScale))
        height: Math.min(parent.height - Math.round(56 * root.uiScale), cardCol.implicitHeight + Math.round(28 * root.uiScale))
        color: Theme.bg
        radius: Math.round((Theme.radius + 4) * root.uiScale)
        border.width: 1
        border.color: Theme.muted
        clip: true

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

            // --- Header: Tabs + Close ---
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(8 * root.uiScale)

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(36 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: Theme.surface

                    RowLayout {
                        anchors { fill: parent; margins: Math.round(3 * root.uiScale) }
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
                                        font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * root.uiScale) }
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

                                HoverHandler { id: tabHover; cursorShape: Qt.PointingHandCursor }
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
                        font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale) }
                    }

                    HoverHandler { id: closeHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { acceptedButtons: Qt.LeftButton; onTapped: root.close() }
                }
            }

            // --- Tab Action Bar ---
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(8 * root.uiScale)

                // Wi-Fi controls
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

                // Bluetooth controls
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

                // VPN controls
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
                    font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale) }
                }
            }

            // --- Inline Wi-Fi Password Prompt ---
            NetworkPasswordBar {
                id: passwordBar
                visible: root.currentTab === "wifi" && root.passwordTarget !== null
                targetNetwork: root.passwordTarget
                uiScale: root.uiScale
                onSubmitted: (net, psk) => {
                    root.passwordTarget = null;
                    Network.connectWifiWithPassword(net, psk);
                    keyTarget.forceActiveFocus();
                }
                onCancelled: root.cancelPassword()
            }

            // --- Error Banner ---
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
                        textFormat: Text.PlainText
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

            // --- Scrollable Tab Content ---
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
                    spacing: 0

                    NetworkWifiTab {
                        visible: root.currentTab === "wifi"
                        Layout.fillWidth: true
                        networks: root.wifiList
                        selectedIndex: root.selectedIndex
                        uiScale: root.uiScale
                        onRowActivated: (idx, net) => {
                            root.selectedIndex = idx;
                            root.activateWifiRow(net);
                        }
                    }

                    NetworkBluetoothTab {
                        visible: root.currentTab === "bluetooth"
                        Layout.fillWidth: true
                        devices: root.btList
                        selectedIndex: root.selectedIndex
                        uiScale: root.uiScale
                        onRowActivated: (idx, dev) => {
                            root.selectedIndex = idx;
                            Network.connectOrPairBluetooth(dev);
                        }
                    }

                    NetworkVpnTab {
                        visible: root.currentTab === "vpn"
                        Layout.fillWidth: true
                        connections: root.vpnList
                        selectedIndex: root.selectedIndex
                        uiScale: root.uiScale
                        onRowActivated: (idx, conn) => {
                            root.selectedIndex = idx;
                            root.activateVpnRow(conn);
                        }
                    }
                }
            }
        }
    }
}
