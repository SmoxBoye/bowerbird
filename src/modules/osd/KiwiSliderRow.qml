import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config

Rectangle {
    id: rowCard

    required property int rowIndex
    required property int activeRow
    required property real uiScale
    required property string title
    required property string subtitle
    required property string valueLabel
    required property real ratio
    required property color accent
    property bool dimmed: false
    property bool allowRowWheel: true
    property bool showToggleBadge: false
    property bool toggleChecked: false

    signal rowActivated(int idx)
    signal valueRequested(real newRatio)
    signal stepRequested(int dir, bool fine)
    signal toggleBadgeClicked()

    readonly property bool selected: activeRow === rowIndex

    Layout.fillWidth: true
    implicitHeight: rowCol.implicitHeight + Math.round(16 * uiScale)
    radius: Math.round(Theme.radius * uiScale)
    color: selected ? Theme.surface : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.45)
    border.width: selected ? 1 : 0
    border.color: dimmed ? Theme.muted : accent
    opacity: dimmed ? 0.58 : 1.0

    Behavior on color {
        ColorAnimation { duration: Theme.animFast }
    }

    Rectangle {
        visible: rowCard.selected
        anchors {
            left: parent.left
            top: parent.top
            bottom: parent.bottom
            margins: Math.round(5 * rowCard.uiScale)
        }
        width: Math.round(3 * rowCard.uiScale)
        radius: Math.round(2 * rowCard.uiScale)
        color: rowCard.dimmed ? Theme.muted : rowCard.accent
    }

    WheelHandler {
        enabled: rowCard.allowRowWheel
        onWheel: event => {
            if (event.angleDelta.y === 0)
                return;
            rowCard.rowActivated(rowCard.rowIndex);
            const fine = (event.modifiers & Qt.ShiftModifier) !== 0;
            const dir = event.angleDelta.y > 0 ? 1 : -1;
            rowCard.stepRequested(dir, fine);
        }
    }

    ColumnLayout {
        id: rowCol
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            leftMargin: Math.round(14 * rowCard.uiScale)
            rightMargin: Math.round(12 * rowCard.uiScale)
            topMargin: Math.round(8 * rowCard.uiScale)
        }
        spacing: Math.round(6 * rowCard.uiScale)

        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(8 * rowCard.uiScale)

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Math.round(1 * rowCard.uiScale)

                Text {
                    Layout.fillWidth: true
                    text: rowCard.title
                    color: Theme.fg
                    elide: Text.ElideRight
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSize * rowCard.uiScale)
                        bold: rowCard.selected
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: rowCard.subtitle
                    color: Theme.muted
                    elide: Text.ElideRight
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Math.max(10, Theme.fontSizeSmall - 1) * rowCard.uiScale)
                    }
                }
            }

            // Optional inline toggle pill (used for Flashbang Guard On/Off)
            Rectangle {
                visible: rowCard.showToggleBadge
                implicitWidth: badgeText.implicitWidth + Math.round(14 * rowCard.uiScale)
                implicitHeight: Math.round(22 * rowCard.uiScale)
                radius: Math.round(6 * rowCard.uiScale)
                color: rowCard.toggleChecked ? Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.2) : Theme.bg
                border.width: 1
                border.color: rowCard.toggleChecked ? Theme.yellow : Theme.muted

                Text {
                    id: badgeText
                    anchors.centerIn: parent
                    text: rowCard.toggleChecked ? "󱐋 ON" : "OFF"
                    color: rowCard.toggleChecked ? Theme.yellow : Theme.muted
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * rowCard.uiScale)
                        bold: true
                    }
                }

                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: {
                        rowCard.rowActivated(rowCard.rowIndex);
                        rowCard.toggleBadgeClicked();
                    }
                }
            }

            Text {
                Layout.minimumWidth: Math.round(52 * rowCard.uiScale)
                horizontalAlignment: Text.AlignRight
                text: rowCard.valueLabel
                color: rowCard.dimmed ? Theme.muted : Theme.fg
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSize * rowCard.uiScale)
                    bold: true
                }
            }
        }

        SliderTrack {
            Layout.fillWidth: true
            implicitHeight: Math.round(18 * rowCard.uiScale)
            uiScale: rowCard.uiScale
            ratio: rowCard.ratio
            trackHeight: 7
            accentColor: rowCard.dimmed ? Theme.muted : rowCard.accent
            thumbColor: rowCard.dimmed ? Theme.muted : Theme.fg
            thumbBorderColor: rowCard.dimmed ? Theme.bg : rowCard.accent

            onDragStarted: rowCard.rowActivated(rowCard.rowIndex)
            onValueDragged: newRatio => rowCard.valueRequested(newRatio)
        }
    }
}
