import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.config

Item {
    id: root

    required property QsMenuEntry entry
    property real uiScale: 1.0
    property bool compact: false
    property bool accordionOpen: false
    property string resolvedIcon: ""

    signal activated(var entry)

    readonly property bool hasButton: entry.buttonType !== QsMenuButtonType.None

    Layout.fillWidth: true
    implicitHeight: entry.isSeparator
        ? Math.round((compact ? 9 : 11) * uiScale)
        : Math.round((compact ? 34 : 38) * uiScale)
    implicitWidth: entry.isSeparator
        ? Math.round((compact ? 200 : 260) * uiScale)
        : rowContent.implicitWidth + Math.round((compact ? 20 : 24) * uiScale)

    Rectangle {
        visible: root.entry.isSeparator
        anchors {
            left: parent.left
            right: parent.right
            leftMargin: Math.round((root.compact ? 6 : 8) * root.uiScale)
            rightMargin: Math.round((root.compact ? 6 : 8) * root.uiScale)
            verticalCenter: parent.verticalCenter
        }
        height: 1
        color: Theme.muted
        opacity: root.compact ? 0.4 : 0.45
    }

    Rectangle {
        visible: !root.entry.isSeparator
        anchors.fill: parent
        radius: Math.round((root.compact ? (Theme.radius - 1) : Theme.radius) * root.uiScale)
        color: (rowHover.hovered && root.entry.enabled) || root.accordionOpen
            ? Theme.surface
            : "transparent"
        opacity: root.entry.enabled ? 1.0 : 0.45

        Behavior on color {
            ColorAnimation { duration: Theme.animFast }
        }

        RowLayout {
            id: rowContent
            anchors {
                fill: parent
                leftMargin: Math.round((root.compact ? 10 : 12) * root.uiScale)
                rightMargin: Math.round((root.compact ? 10 : 12) * root.uiScale)
            }
            spacing: Math.round((root.compact ? 8 : 10) * root.uiScale)

            Text {
                visible: root.hasButton
                text: {
                    const checked = root.entry.checkState === Qt.Checked;
                    if (root.entry.buttonType === QsMenuButtonType.RadioButton)
                        return checked ? "󰄴" : "󰄰";
                    return checked ? "󰄲" : "󰄱";
                }
                color: root.entry.checkState === Qt.Checked ? Theme.accent : Theme.muted
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round((Theme.fontSize + (root.compact ? 2 : 3)) * root.uiScale)
                }
            }

            IconImage {
                visible: !root.hasButton && root.resolvedIcon !== ""
                source: root.resolvedIcon
                implicitSize: Math.round((root.compact ? 16 : 18) * root.uiScale)
                asynchronous: true
                mipmap: true
            }

            Text {
                Layout.fillWidth: true
                text: root.entry.text
                textFormat: Text.PlainText
                color: root.accordionOpen ? Theme.accent : Theme.fg
                elide: Text.ElideRight
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round((Theme.fontSize + (root.compact ? 0 : 1)) * root.uiScale)
                    bold: root.accordionOpen
                }
            }

            Text {
                visible: !root.compact && root.entry.hasChildren
                text: root.accordionOpen ? "󰅀" : "󰅂"
                color: root.accordionOpen ? Theme.accent : Theme.muted
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round((Theme.fontSize + 3) * root.uiScale)
                }
            }
        }

        HoverHandler {
            id: rowHover
            cursorShape: root.entry.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        }

        TapHandler {
            enabled: root.entry.enabled
            acceptedButtons: Qt.LeftButton
            onTapped: root.activated(root.entry)
        }
    }
}
