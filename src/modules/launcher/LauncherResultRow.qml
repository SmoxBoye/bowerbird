import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.config

Rectangle {
    id: root

    required property var item
    required property bool isSelected
    property real uiScale: 1.0

    signal activated()

    Layout.fillWidth: true
    implicitHeight: Math.round(46 * uiScale)
    radius: Math.round(Theme.radius * uiScale)
    color: isSelected
        ? Theme.surface
        : (rowHover.hovered ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.55) : "transparent")

    Behavior on color {
        ColorAnimation { duration: Theme.animFast }
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: Math.round(12 * root.uiScale)
            rightMargin: Math.round(12 * root.uiScale)
        }
        spacing: Math.round(12 * root.uiScale)

        Item {
            implicitWidth: Math.round(24 * root.uiScale)
            implicitHeight: Math.round(24 * root.uiScale)

            IconImage {
                id: appIcon
                anchors.centerIn: parent
                visible: root.item.icon !== "" && status !== Image.Error
                source: root.item.icon
                implicitSize: Math.round(22 * root.uiScale)
                asynchronous: true
                mipmap: true
            }

            Text {
                anchors.centerIn: parent
                visible: !appIcon.visible
                text: root.item.glyph
                color: root.item.accentColor
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round((Theme.fontSize + 4) * root.uiScale)
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1

            Text {
                Layout.fillWidth: true
                text: root.item.title
                textFormat: Text.PlainText
                color: root.item.kind === "calc"
                    ? Theme.green
                    : (root.item.destructive ? root.item.accentColor : Theme.fg)
                elide: Text.ElideRight
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                    bold: root.isSelected || root.item.kind === "calc"
                }
            }

            Text {
                visible: root.item.subtitle !== ""
                Layout.fillWidth: true
                text: root.item.subtitle
                textFormat: Text.PlainText
                color: Theme.muted
                elide: Text.ElideRight
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                }
            }
        }

        // Optional badge pill (e.g. Riichi Mahjong Han/rule tag)
        Rectangle {
            visible: !!root.item.badge
            implicitHeight: Math.round(22 * root.uiScale)
            implicitWidth: rowBadge.implicitWidth + Math.round(12 * root.uiScale)
            radius: Math.round(5 * root.uiScale)
            color: Qt.rgba(root.item.accentColor.r, root.item.accentColor.g, root.item.accentColor.b, 0.16)
            border.width: 1
            border.color: Qt.rgba(root.item.accentColor.r, root.item.accentColor.g, root.item.accentColor.b, 0.5)

            Text {
                id: rowBadge
                anchors.centerIn: parent
                text: root.item.badge || ""
                textFormat: Text.PlainText
                color: root.item.accentColor
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Math.max(10, Theme.fontSizeSmall - 1) * root.uiScale)
                    bold: true
                }
            }
        }

        Text {
            visible: root.isSelected
            text: {
                if (root.item.destructive)
                    return "󰀪";
                if (root.item.kind === "calc" || root.item.kind === "yaku")
                    return "󰆏";
                if (root.item.kind === "provider") {
                    if (root.item.actionType === "copy")
                        return "󰆏";
                    if (root.item.actionType === "open")
                        return "󰏌";
                    if (root.item.actionType === "query")
                        return "󰁔";
                }
                return "󰌑";
            }
            color: root.item.destructive ? root.item.accentColor : Theme.muted
            font {
                family: Theme.fontFamily
                pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
            }
        }
    }

    HoverHandler {
        id: rowHover
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        acceptedButtons: Qt.LeftButton
        onTapped: root.activated()
    }
}
