import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

PanelWindow {
    id: root

    // Theme
    property color colBg: "#1a1b26"
    property color colFg: "#a9b1d6"
    property color colMuted: "#444b6a"
    property color colCyan: "#0db9d7"
    property color colBlue: "#bcd0fb"
    property color colYellow: "#e0af68"
    property string fontFamily: "JetBrainsMono Nerd Font"
    property int fontSize: 14

    // System data
    property real cpuUsage: 0
    property int memUsage: 0
    property string mouseBattery: "Offline"
    property bool compacting: false
    property real lastCpuIdle: 0
    property real lastCpuTotal: 0
    property real smoothingFactor: 0.3

    // Sliding Door State
    property bool superHeld: false

    // --- PROCESSES ---
    Process {
        id: cpuProc
        command: ["sh", "-c", "head -1 /proc/stat"]
        stdout: SplitParser {
            onRead: data => {
                if (!data)
                    return;
                var p = data.trim().split(/\s+/);
                if (p[0] !== "cpu")
                    return;
                var idle = parseInt(p[4]);
                var total = 0;
                for (var i = 1; i <= 7; i++) {
                    total += parseInt(p[i]);
                }

                if (lastCpuTotal > 0) {
                    var diffTotal = total - lastCpuTotal;
                    var diffIdle = idle - lastCpuIdle;

                    if (diffTotal > 0) {
                        var rawUsage = 100 * (1 - (diffIdle / diffTotal));
                        cpuUsage = (rawUsage * smoothingFactor) + (cpuUsage * (1 - smoothingFactor));
                    }
                }

                lastCpuTotal = total;
                lastCpuIdle = idle;
            }
        }
    }

    Process {
        id: memProc
        command: ["sh", "-c", "free | grep Mem"]
        stdout: SplitParser {
            onRead: data => {
                if (!data)
                    return;
                var parts = data.trim().split(/\s+/);
                var total = parseInt(parts[1]) || 1;
                var used = parseInt(parts[2]) || 0;
                memUsage = Math.round(100 * used / total);
            }
        }
    }

    Process {
        id: batteryProc
        command: ["sh", "-c", "solaar show 'PRO X Wireless' | grep -i 'Battery' | grep -oP '\\d+%' | head -n1"]
        stdout: SplitParser {
            onRead: data => {
                if (!data) {
                    mouseBattery = "Offline";
                    return;
                }
                var percent = data.trim();
                if (percent) {
                    mouseBattery = percent;
                } else {
                    mouseBattery = "Offline";
                }
            }
        }
    }

    Timer {
        id: masterUpdateTimer
        interval: 2000
        running: true
        repeat: true
        onTriggered: {
            cpuProc.running = true;
            memProc.running = true;
        }
    }

    Timer {
        id: batteryTimer
        interval: 120000
        running: true
        repeat: true
        onTriggered: batteryProc.running = true
    }

    Process {
        id: compactProc
        command: ["sh", "-c", ""]
        running: false
    }

    Timer {
        id: compactResetTimer
        interval: 500
        running: false
        repeat: false
        onTriggered: finishCompact()
    }

    // --- SHORTCUTS ---
    GlobalShortcut {
        description: "Compact workspaces"
        name: "compact-workspaces"
        onPressed: compactWorkspaces()
    }

    // Exposed to Hyprland to trigger the sliding doors
    GlobalShortcut {
        description: "Toggle Workspace Doors"
        name: "toggle-doors"
        onPressed: root.superHeld = true
        onReleased: root.superHeld = false
    }

    // --- WORKSPACE COMPACTION ---

    function isCompact(idsArray) {
        for (var i = 0; i < idsArray.length; i++) {
            if (idsArray[i] !== i + 1)
                return false;
        }
        return true;
    }

    function compactWorkspaces() {
        var wsModel = Hyprland.workspaces;
        if (compacting || wsModel.length === 0)
            return;

        // FIX: Extract IDs manually since .map() fails on UntypedObjectModel
        var ids = [];
        for (var i = 0; i < wsModel.length; i++) {
            ids.push(wsModel[i].id);
        }
        ids.sort((a, b) => a - b);

        if (isCompact(ids))
            return;
        compacting = true;

        var currentWs = Hyprland.focusedWorkspace?.id;
        var newCurrentWs = 0;
        for (var j = 0; j < ids.length; j++) {
            if (ids[j] === currentWs) {
                newCurrentWs = j + 1;
                break;
            }
        }

        compactProc.command = ["sh", "-c", "hyprctl workspaces -j | jq -r '.[].id' | sort -n | nl -w1 -s' ' | while read newId oldId; do " + "hyprctl clients -j | jq -r --arg ws \"$oldId\" '.[] | select(.workspace.id == ($ws | tonumber)) | .address' | while read addr; do " + "hyprctl dispatch movetoworkspacesilent $newId,address:$addr 2>/dev/null; done; done" + (newCurrentWs > 0 ? "; hyprctl dispatch workspace " + newCurrentWs : "")];
        compactProc.running = true;
        compactResetTimer.running = true;
    }

    function finishCompact() {
        compacting = false;
    }

    function getIconsForWorkspace(id) {
        let iconPaths = [];
        for (var i = 0; i < Hyprland.toplevels.values.length; i++) {
            var toplevel = Hyprland.toplevels.values[i];

            if (toplevel && toplevel.workspace && toplevel.workspace.id === id) {
                // NixOS Tip: Try class first, then appId.
                // Often NixOS apps have classes like "firefox" but appIds like "firefox-wayland"
                let appId = toplevel.class || (toplevel.wayland ? toplevel.wayland.appId : "");

                // Log this to your terminal so you can see what NixOS is reporting
                console.log("Checking App: " + appId);

                let entry = DesktopEntries.byId(appId);
                if (entry && entry.icon) {
                    let path = Quickshell.iconPath(entry.icon);
                    if (path) {
                        iconPaths.push(path);
                    }
                }
            }
        }
        return iconPaths;
    }
    // --- UI LAYOUT ---

    anchors.top: true
    anchors.left: true
    anchors.right: true
    implicitHeight: 35
    color: "transparent"

    RowLayout {
        anchors.fill: parent
        anchors.margins: 4
        spacing: 12

        // --- SPRING-LOADED SLIDING DOOR ACCORDION ---
        Rectangle {
            id: workspaceContainer
            color: compacting ? root.colCyan : root.colBg
            radius: 8
            implicitHeight: 26

            Layout.minimumWidth: 40
            Layout.preferredWidth: wsRow.implicitWidth + 24
            Layout.maximumWidth: 300

            HoverHandler {
                id: doorTrigger
            }

            Row {
                id: wsRow
                anchors.centerIn: parent
                spacing: 6

                property int activeWsId: Hyprland.focusedWorkspace?.id || 0

                Repeater {
                    model: Hyprland.workspaces

                    Rectangle {
                        id: wsNeedle
                        height: 18
                        radius: width / 2
                        anchors.verticalCenter: parent.verticalCenter
                        visible: modelData.monitor.name === root.screen.name

                        // --- THE NEW NEIGHBOR LOGIC ---
                        property bool isActive: modelData.id === wsRow.activeWsId

                        property bool isNeighbor: {
                            // 1. Get all workspaces on THIS monitor only
                            let monitorWorkspaces = [];
                            for (let i = 0; i < Hyprland.workspaces.values.length; i++) {
                                if (Hyprland.workspaces.values[i].monitor.name === root.screen.name) {
                                    monitorWorkspaces.push(Hyprland.workspaces.values[i].id);
                                }
                            }

                            // 2. Sort them so we know the visual order (1, 4, 5)
                            monitorWorkspaces.sort((a, b) => a - b);

                            // 3. Find where we are and where the active one is
                            let myIndex = monitorWorkspaces.indexOf(modelData.id);
                            let activeIndex = monitorWorkspaces.indexOf(wsRow.activeWsId);

                            // 4. We are a neighbor if our index is +/- 1 from the active index
                            return Math.abs(myIndex - activeIndex) === 1;
                        }

                        // The door is "Open" if:
                        // 1. It's the one you're currently on
                        // 2. OR it's a neighbor AND the mouse is over the bar (or Super is held)
                        property bool isExpanded: isActive || (isNeighbor && (doorTrigger.hovered || root.superHeld))

                        // Icons for this specific needle
                        property var icons: getIconsForWorkspace(modelData.id)

                        // Dynamic Width
                        width: {
                            let contentWidth = (icons.length * 20) + 12;
                            if (isActive)
                                return Math.max(40, contentWidth);
                            if (isExpanded)
                                return Math.max(30, contentWidth);
                            return 4; // Collapsed needles for everything else
                        }

                        color: isActive ? root.colCyan : (isExpanded ? root.colMuted : root.colFg)
                        opacity: isActive ? 1.0 : (isExpanded ? 0.8 : 0.3)

                        // Smooth animations
                        Behavior on width {
                            NumberAnimation {
                                duration: 250
                                easing.type: Easing.OutExpo
                            }
                        }
                        Behavior on color {
                            ColorAnimation {
                                duration: 200
                            }
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 4
                            opacity: parent.width > 20 ? 1 : 0
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 150
                                }
                            }

                            // Show ID if Active and no windows are open there
                            Text {
                                visible: wsNeedle.isActive && wsNeedle.icons.length === 0
                                text: modelData.id
                                color: root.colBg
                                font {
                                    family: root.fontFamily
                                    pixelSize: 11
                                    bold: true
                                }
                            }

                            // The App Icons
                            Repeater {
                                model: wsNeedle.icons
                                Image {
                                    source: modelData
                                    width: 16
                                    height: 16
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                }
                            }
                        }
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton

                onClicked: mouse => {
                    if (mouse.button === Qt.LeftButton) {
                        compactWorkspaces();
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
        }

        // CPU
        Rectangle {
            id: cpuRect
            color: root.colBg
            radius: 8
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            implicitWidth: cpuMetrics.width + 24
            implicitHeight: cpuMetrics.height + 12

            TextMetrics {
                id: cpuMetrics
                text: "CPU: 100%"
                font {
                    family: root.fontFamily
                    pixelSize: root.fontSize
                    bold: true
                }
            }

            Text {
                anchors.centerIn: parent
                text: "CPU: " + Math.round(root.cpuUsage) + "%"
                color: root.colYellow
                font {
                    family: root.fontFamily
                    pixelSize: root.fontSize
                    bold: true
                }
            }
        }

        // Memory
        Rectangle {
            id: memRect
            color: root.colBg
            radius: 8
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            implicitWidth: memMetrics.width + 24
            implicitHeight: memMetrics.height + 12

            TextMetrics {
                id: memMetrics
                text: "Mem: 100%"
                font {
                    family: root.fontFamily
                    pixelSize: root.fontSize
                    bold: true
                }
            }

            Text {
                anchors.centerIn: parent
                text: "Mem: " + memUsage + "%"
                color: root.colCyan
                font {
                    family: root.fontFamily
                    pixelSize: root.fontSize
                    bold: true
                }
            }
        }

        // Mouse Battery
        Rectangle {
            id: batteryRect
            color: root.colBg
            radius: 8
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            implicitHeight: batteryText.contentHeight + 12
            implicitWidth: batteryText.contentWidth + 24

            Text {
                id: batteryText
                anchors.centerIn: parent
                text: "󰍽 " + mouseBattery
                color: root.colYellow
                font {
                    family: root.fontFamily
                    pixelSize: root.fontSize
                    bold: true
                }
            }
        }

        // Clock
        Rectangle {
            id: clockRect
            color: root.colBg
            radius: 8
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            implicitWidth: clockMetrics.width + 24
            implicitHeight: clockMetrics.height + 12

            TextMetrics {
                id: clockMetrics
                text: "Mon, Jan 01 - 00:00"
                font {
                    family: root.fontFamily
                    pixelSize: root.fontSize
                    bold: true
                }
            }

            Text {
                id: clock
                anchors.centerIn: parent
                color: root.colBlue
                font {
                    family: root.fontFamily
                    pixelSize: root.fontSize
                    bold: true
                }
                text: Qt.formatDateTime(new Date(), "ddd, MMM dd - HH:mm")

                Timer {
                    interval: 1000
                    running: true
                    repeat: true
                    onTriggered: clock.text = Qt.formatDateTime(new Date(), "ddd, MMM dd - HH:mm")
                }
            }
        }
    }
}
