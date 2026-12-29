import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services

Rectangle {
    id: root

    required property string kind
    property var streamNode: null
    property var pickerItems: []
    property int pickerIndex: 0
    property real uiScale: 1.0

    signal itemCommitted(var item)

    Layout.fillWidth: true
    Layout.leftMargin: Math.round(12 * uiScale)
    implicitHeight: pickerCol.implicitHeight + Math.round(12 * uiScale)
    radius: Math.round(Theme.radius * uiScale)
    color: Theme.surface
    border.width: 1
    border.color: Theme.accent

    ColumnLayout {
        id: pickerCol
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: Math.round(6 * root.uiScale)
        }
        spacing: Math.round(3 * root.uiScale)

        Repeater {
            model: root.visible ? root.pickerItems : []

            Rectangle {
                id: devRow
                required property var modelData
                required property int index

                readonly property bool isFollowDefault: !!(modelData && modelData.__followDefault)
                readonly property bool isProfile: root.kind === "profile"
                readonly property bool isFocused: index === root.pickerIndex
                readonly property bool isCurrent: {
                    if (isFollowDefault)
                        return false;
                    if (isProfile)
                        return !!(modelData && (modelData.active || modelData.name === Klang.activeProfile));
                    const cur = root.kind === "sink"
                        ? Audio.sink
                        : (root.kind === "source" ? Audio.source : Audio.streamSink(root.streamNode));
                    return !!(cur && modelData && cur.id === modelData.id);
                }
                readonly property bool itemHasFx: !isFollowDefault && !isProfile && Audio.hasFx(modelData)
                readonly property bool itemFxActive: itemHasFx && Audio.fxActive(modelData)
                readonly property bool itemIsVirtual: !isFollowDefault && !isProfile && Audio.isVirtualBus(modelData)

                Layout.fillWidth: true
                implicitHeight: Math.round(34 * root.uiScale)
                radius: Math.round(6 * root.uiScale)
                color: isFocused
                    ? Theme.bg
                    : (devHover.hovered ? Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.55) : "transparent")

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: Math.round(10 * root.uiScale)
                        rightMargin: Math.round(10 * root.uiScale)
                    }
                    spacing: Math.round(8 * root.uiScale)

                    Text {
                        text: devRow.isFollowDefault
                            ? (devRow.isFocused ? "▸" : "↺")
                            : (devRow.isCurrent ? "●" : (devRow.isFocused ? "▸" : " "))
                        color: devRow.isFollowDefault
                            ? (devRow.isFocused ? Theme.accent : Theme.muted)
                            : (devRow.isCurrent ? Theme.green : Theme.accent)
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            bold: true
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: devRow.isFollowDefault
                            ? "Follow default output"
                            : (devRow.isProfile
                                ? String(devRow.modelData.name || "Profile")
                                : Audio.displayName(devRow.modelData, "Device"))
                        textFormat: Text.PlainText
                        color: devRow.isFollowDefault
                            ? (devRow.isFocused ? Theme.fg : Theme.muted)
                            : (devRow.isCurrent ? Theme.green : (devRow.isFocused ? Theme.fg : Theme.blue))
                        elide: Text.ElideRight
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            bold: devRow.isFocused || devRow.isCurrent
                        }
                    }

                    Rectangle {
                        visible: devRow.itemIsVirtual
                        implicitWidth: busBadgeText.implicitWidth + Math.round(10 * root.uiScale)
                        implicitHeight: Math.round(18 * root.uiScale)
                        radius: Math.round(4 * root.uiScale)
                        color: Qt.rgba(Theme.blue.r, Theme.blue.g, Theme.blue.b, 0.16)
                        border.width: 1
                        border.color: Theme.blue

                        Text {
                            id: busBadgeText
                            anchors.centerIn: parent
                            text: "BUS"
                            color: Theme.blue
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Math.max(9, Theme.fontSizeSmall - 2) * root.uiScale)
                                bold: true
                            }
                        }
                    }

                    Rectangle {
                        visible: devRow.itemHasFx
                        implicitWidth: fxBadgeText.implicitWidth + Math.round(10 * root.uiScale)
                        implicitHeight: Math.round(18 * root.uiScale)
                        radius: Math.round(4 * root.uiScale)
                        color: devRow.itemFxActive
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                            : "transparent"
                        border.width: 1
                        border.color: devRow.itemFxActive ? Theme.accent : Theme.muted

                        Text {
                            id: fxBadgeText
                            anchors.centerIn: parent
                            text: "FX"
                            color: devRow.itemFxActive ? Theme.accent : Theme.muted
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Math.max(9, Theme.fontSizeSmall - 2) * root.uiScale)
                                bold: true
                                strikeout: !devRow.itemFxActive
                            }
                        }
                    }

                    Text {
                        visible: devRow.isFocused
                        text: "󰌑"
                        color: Theme.accent
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        }
                    }
                }

                HoverHandler {
                    id: devHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: root.itemCommitted(devRow.modelData)
                }
            }
        }

        Text {
            visible: root.pickerItems.length === 0
            Layout.fillWidth: true
            Layout.margins: Math.round(8 * root.uiScale)
            text: root.kind === "profile" ? "No profiles available" : "No devices available"
            color: Theme.muted
            font {
                family: Theme.fontFamily
                pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
            }
        }
    }
}
