import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.config
import qs.services
import qs.components

Pill {
    id: root

    highlighted: ShellState.compactingMonitor !== ""
    clip: true

    ScriptModel {
        id: sortedMonitorsModel
        values: Workspaces.sortedMonitors()
    }

    Row {
        id: groupsRow
        spacing: Math.round(8 * root.uiScale)

        Repeater {
            model: sortedMonitorsModel

            Row {
                id: monitorSlot

                required property HyprlandMonitor modelData
                required property int index

                readonly property string monitorName: modelData ? modelData.name : ""
                readonly property bool isFocusedMonitor: Hyprland.focusedMonitor && Hyprland.focusedMonitor.name === monitorName
                readonly property int activeWsId: modelData && modelData.activeWorkspace ? modelData.activeWorkspace.id : -1
                readonly property int activeIndex: {
                    const list = groupWorkspaces.values;
                    for (let i = 0; i < list.length; i++) {
                        if (list[i] && list[i].id === activeWsId)
                            return i;
                    }
                    return -1;
                }

                visible: groupWorkspaces.values.length > 0
                spacing: Math.round(8 * root.uiScale)

                ScriptModel {
                    id: groupWorkspaces
                    values: Workspaces.workspacesForMonitor(monitorSlot.monitorName)
                }

                // Subtle separator between monitor groups
                Rectangle {
                    visible: monitorSlot.index > 0
                    width: Math.max(1, Math.round(2 * root.uiScale))
                    height: Math.round(10 * root.uiScale)
                    radius: width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.muted
                    opacity: 0.55
                }

                Item {
                    id: groupHitArea
                    implicitWidth: wsRow.implicitWidth
                    implicitHeight: wsRow.implicitHeight
                    width: implicitWidth
                    height: implicitHeight
                    anchors.verticalCenter: parent.verticalCenter

                    HoverHandler {
                        id: groupHover
                    }

                    TapHandler {
                        acceptedButtons: Qt.RightButton
                        onTapped: Workspaces.compactMonitor(monitorSlot.monitorName)
                    }

                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: event => {
                            if (event.angleDelta.y !== 0)
                                Workspaces.cycleMonitor(monitorSlot.monitorName, event.angleDelta.y > 0 ? -1 : 1);
                        }
                    }

                    Row {
                        id: wsRow
                        spacing: Math.round(5 * root.uiScale)

                        Repeater {
                            model: groupWorkspaces

                            Rectangle {
                                id: wsNeedle

                                required property HyprlandWorkspace modelData
                                required property int index

                                readonly property bool isMonitorActive: modelData.id === monitorSlot.activeWsId
                                readonly property bool isFocusedWs: monitorSlot.isFocusedMonitor && isMonitorActive
                                readonly property bool isNeighbor: monitorSlot.activeIndex >= 0 && Math.abs(index - monitorSlot.activeIndex) === 1
                                readonly property bool isExpanded: isMonitorActive || (isNeighbor && (groupHover.hovered || ShellState.doorsHeld))
                                readonly property int resolvedIconCount: {
                                    let count = 0;
                                    const wins = modelData.toplevels.values;
                                    for (let i = 0; i < wins.length; i++) {
                                        if (Workspaces.iconForToplevel(wins[i]) !== "")
                                            count++;
                                    }
                                    return count;
                                }

                                height: Math.round(18 * root.uiScale)
                                radius: Math.min(height / 2, width / 2)
                                anchors.verticalCenter: parent.verticalCenter
                                clip: true

                                width: {
                                    const contentWidth = iconRow.implicitWidth + Math.round(14 * root.uiScale);
                                    if (isFocusedWs)
                                        return Math.max(Math.round(Config.workspaces.activeMinWidth * root.uiScale), contentWidth);
                                    if (isMonitorActive)
                                        return Math.max(Math.round(Config.workspaces.neighborMinWidth * root.uiScale), contentWidth);
                                    if (isExpanded)
                                        return Math.max(Math.round(Config.workspaces.neighborMinWidth * root.uiScale), contentWidth);
                                    return Math.max(2, Math.round(Config.workspaces.needleWidth * root.uiScale));
                                }

                                color: isFocusedWs
                                    ? Theme.accent
                                    : (modelData.urgent
                                        ? Theme.red
                                        : (isMonitorActive
                                            ? Theme.surface
                                            : (isExpanded ? Theme.muted : Theme.fg)))
                                border.width: (isMonitorActive && !isFocusedWs && !modelData.urgent) ? 1 : 0
                                border.color: Theme.blue
                                opacity: isFocusedWs ? 1.0 : (isMonitorActive ? 0.95 : (isExpanded ? 0.85 : 0.35))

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
                                    spacing: Math.round(4 * root.uiScale)
                                    opacity: wsNeedle.width > Math.round(20 * root.uiScale) ? 1 : 0

                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: Theme.animFast
                                        }
                                    }

                                    Text {
                                        visible: wsNeedle.isMonitorActive && wsNeedle.resolvedIconCount === 0
                                        text: wsNeedle.modelData.id
                                        color: wsNeedle.isFocusedWs ? Theme.bg : Theme.blue
                                        anchors.verticalCenter: parent.verticalCenter
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                            bold: true
                                        }
                                    }

                                    Repeater {
                                        model: wsNeedle.modelData.toplevels

                                        Image {
                                            id: appIcon
                                            required property HyprlandToplevel modelData
                                            readonly property string iconSource: Workspaces.iconForToplevel(modelData)
                                            readonly property int scaledIconSize: Math.round(Config.workspaces.iconSize * root.uiScale)

                                            visible: iconSource !== ""
                                            source: iconSource
                                            width: visible ? scaledIconSize : 0
                                            height: visible ? scaledIconSize : 0
                                            sourceSize.width: scaledIconSize * 2
                                            sourceSize.height: scaledIconSize * 2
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
            }
        }
    }
}
