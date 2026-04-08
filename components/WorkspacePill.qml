import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Rectangle {
    id: workspaceContainer

    property bool compacting: false
    property bool superHeld: false
    property string screenName: ""
    property var desktopEntries: typeof DesktopEntries !== 'undefined' ? DesktopEntries : null

    signal compactRequested()

    function requestCompact() {
        compactRequested();
    }

    color: compacting ? theme.colCyan : theme.colBg
    radius: 8
    implicitHeight: 26

    anchors.horizontalCenter: parent.horizontalCenter
    anchors.verticalCenter: parent.verticalCenter
    width: wsRow.implicitWidth + 24
    clip: true

    HoverHandler {
        id: doorTrigger
    }

    Row {
        id: wsRow
        spacing: 6
        height: parent.height
        anchors.verticalCenter: parent.verticalCenter
        anchors.horizontalCenter: parent.horizontalCenter

        property int activeWsId: Hyprland.focusedWorkspace?.id || 0

        function getIconsForWorkspace(id) {
            if (!desktopEntries)
                return [];
            let iconPaths = [];
            for (var i = 0; i < Hyprland.toplevels.values.length; i++) {
                var toplevel = Hyprland.toplevels.values[i];
                if (toplevel && toplevel.workspace && toplevel.workspace.id === id) {
                    let appId = toplevel.class || (toplevel.wayland ? toplevel.wayland.appId : "");
                    let entry = desktopEntries.byId(appId);
                    if (entry && entry.icon) {
                        let path = Quickshell.iconPath(entry.icon);
                        if (path)
                            iconPaths.push(path);
                    }
                }
            }
            return iconPaths;
        }

        Repeater {
            model: Hyprland.workspaces

            Rectangle {
                id: wsNeedle
                height: 18
                radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                visible: modelData.monitor && modelData.monitor.name === workspaceContainer.screenName

                property bool isActive: modelData.id === wsRow.activeWsId

                property bool isNeighbor: {
                    let monitorWorkspaces = [];
                    for (let i = 0; i < Hyprland.workspaces.values.length; i++) {
                        let ws = Hyprland.workspaces.values[i];
                        if (ws && ws.monitor && ws.monitor.name === workspaceContainer.screenName) {
                            monitorWorkspaces.push(ws.id);
                        }
                    }
                    monitorWorkspaces.sort((a, b) => a - b);
                    let myIndex = monitorWorkspaces.indexOf(modelData.id);
                    let activeIndex = monitorWorkspaces.indexOf(wsRow.activeWsId);
                    return Math.abs(myIndex - activeIndex) === 1;
                }

                property bool isExpanded: isActive || (isNeighbor && (doorTrigger.hovered || workspaceContainer.superHeld))
                property var icons: wsRow.getIconsForWorkspace(modelData.id)

                width: {
                    let contentWidth = (icons.length * 20) + 12;
                    if (isActive)
                        return Math.max(40, contentWidth);
                    if (isExpanded)
                        return Math.max(30, contentWidth);
                    return 4;
                }

                color: isActive ? theme.colCyan : (isExpanded ? theme.colMuted : theme.colFg)
                opacity: isActive ? 1.0 : (isExpanded ? 0.8 : 0.3)

                Behavior on width {
                    NumberAnimation {
                        duration: theme.animSpeed
                        easing.type: theme.animEasing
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

                    Text {
                        visible: wsNeedle.isActive && wsNeedle.icons.length === 0
                        text: modelData.id
                        color: theme.colBg
                        font {
                            family: theme.fontFamily
                            pixelSize: 11
                            bold: true
                        }
                    }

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
            if (mouse.button === Qt.LeftButton)
                requestCompact();
        }
    }
}