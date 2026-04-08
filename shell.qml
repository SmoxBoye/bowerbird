import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "./components"

PanelWindow {
    id: root

    property Theme theme: Theme {}

    property real cpuUsage: 0
    property int memUsage: 0
    property string mouseBattery: "Offline"
    property bool compacting: false
    property bool wsPillCompacting: false

    property real lastCpuIdle: 0
    property real lastCpuTotal: 0
    property real smoothingFactor: 0.3

    property bool superHeld: false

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
                mouseBattery = percent ? percent : "Offline";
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

    Timer {
        id: startupSync
        interval: 500
        running: true
        repeat: false
        onTriggered: {
            Hyprland.refreshToplevels();
            wsPillCompacting = !wsPillCompacting;
            wsPillCompacting = !wsPillCompacting;
        }
    }

    GlobalShortcut {
        description: "Compact workspaces"
        name: "compact-workspaces"
        onPressed: compactWorkspaces()
    }

    GlobalShortcut {
        description: "Toggle Workspace Doors"
        name: "toggle-doors"
        onPressed: root.superHeld = true
        onReleased: root.superHeld = false
    }

    function isCompact(arr) {
        for (var i = 0; i < arr.length; i++) {
            if (arr[i] !== i + 1)
                return false;
        }
        return true;
    }

    function compactWorkspaces() {
        var wsModel = Hyprland.workspaces;
        if (compacting || wsModel.length === 0)
            return;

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

    anchors.top: true
    anchors.left: true
    anchors.right: true
    implicitHeight: 35
    color: "transparent"

    RowLayout {
        anchors.fill: parent
        anchors.margins: 4
        spacing: 12

        MenuButton {}

        WorkspacePill {
            id: wsPill
            compacting: wsPillCompacting
            superHeld: root.superHeld
            screenName: root.screen.name
            desktopEntries: DesktopEntries
            onCompactRequested: compactWorkspaces()
        }

        Binding {
            target: root
            property: "compacting"
            value: wsPill.compacting
        }

        Item {
            Layout.fillWidth: true
        }

        SystemStats {
            cpuUsage: root.cpuUsage
            memUsage: root.memUsage
            mouseBattery: root.mouseBattery
        }
    }
}