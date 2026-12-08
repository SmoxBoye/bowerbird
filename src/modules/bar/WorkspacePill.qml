import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.config
import qs.services
import qs.components

Pill {
    id: root

    required property HyprlandMonitor monitor
    required property string screenName

    readonly property int activeWsId: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
    readonly property int activeIndex: {
        const list = monitorWorkspaces.values;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].id === activeWsId)
                return i;
        }
        return -1;
    }

    highlighted: ShellState.compactingMonitor === screenName
    rightClickable: true
    scrollable: true
    clip: true

    onRightClicked: Workspaces.compactMonitor(root.screenName)
    onWheeled: deltaY => Workspaces.cycleMonitor(root.screenName, deltaY > 0 ? -1 : 1)

    ScriptModel {
        id: monitorWorkspaces
        values: Workspaces.workspacesForMonitor(root.screenName)
    }

    Row {
        id: wsRow
        spacing: 6
        height: Theme.pillHeight

        Repeater {
            model: monitorWorkspaces

            Rectangle {
                id: wsNeedle

                required property HyprlandWorkspace modelData
                required property int index

                readonly property bool isActive: modelData.id === root.activeWsId
                readonly property bool isNeighbor: root.activeIndex >= 0 && Math.abs(index - root.activeIndex) === 1
                readonly property bool isExpanded: isActive || (isNeighbor && (root.hovered || ShellState.doorsHeld))
                readonly property int resolvedIconCount: {
                    let count = 0;
                    const wins = modelData.toplevels.values;
                    for (let i = 0; i < wins.length; i++) {
                        if (Workspaces.iconForToplevel(wins[i]) !== "")
                            count++;
                    }
                    return count;
                }

                height: 18
                radius: Math.min(height / 2, width / 2)
                anchors.verticalCenter: parent.verticalCenter
                clip: true

                width: {
                    const contentWidth = iconRow.implicitWidth + 14;
                    if (isActive)
                        return Math.max(Config.workspaces.activeMinWidth, contentWidth);
                    if (isExpanded)
                        return Math.max(Config.workspaces.neighborMinWidth, contentWidth);
                    return Config.workspaces.needleWidth;
                }

                color: isActive
                    ? Theme.accent
                    : (modelData.urgent ? Theme.red : (isExpanded ? Theme.muted : Theme.fg))
                opacity: isActive ? 1.0 : (isExpanded ? 0.85 : 0.35)

                Behavior on width {
                    NumberAnimation {
                        duration: Theme.animFast
                        easing.type: Theme.animEasing
                    }
                }
                Behavior on color {
                    ColorAnimation {
                        duration: Theme.animNormal
                    }
                }
                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.animFast
                    }
                }

                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: Workspaces.activateWorkspace(wsNeedle.modelData)
                }

                Row {
                    id: iconRow
                    anchors.centerIn: parent
                    spacing: 4
                    opacity: wsNeedle.width > 20 ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.animFast
                        }
                    }

                    Text {
                        visible: wsNeedle.isActive && wsNeedle.resolvedIconCount === 0
                        text: wsNeedle.modelData.id
                        color: Theme.bg
                        anchors.verticalCenter: parent.verticalCenter
                        font {
                            family: Theme.fontFamily
                            pixelSize: Theme.fontSizeSmall
                            bold: true
                        }
                    }

                    Repeater {
                        model: wsNeedle.modelData.toplevels

                        Image {
                            id: appIcon
                            required property HyprlandToplevel modelData
                            readonly property string iconSource: Workspaces.iconForToplevel(modelData)

                            visible: iconSource !== ""
                            source: iconSource
                            width: visible ? Config.workspaces.iconSize : 0
                            height: visible ? Config.workspaces.iconSize : 0
                            sourceSize.width: Config.workspaces.iconSize * 2
                            sourceSize.height: Config.workspaces.iconSize * 2
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }
        }
    }
}
