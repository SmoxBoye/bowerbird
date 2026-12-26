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
                readonly property bool isFocused: index === root.pickerIndex
                readonly property bool isCurrent: {
                    if (isFollowDefault)
                        return false;
                    const cur = root.kind === "sink"
                        ? Audio.sink
                        : (root.kind === "source" ? Audio.source : Audio.streamSink(root.streamNode));
                    return !!(cur && modelData && cur.id === modelData.id);
                }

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
                            : Audio.displayName(devRow.modelData, "Device")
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
            text: "No devices available"
            color: Theme.muted
            font {
                family: Theme.fontFamily
                pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
            }
        }
    }
}
