import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

ColumnLayout {
    id: block

    required property int rowIndex
    required property int activeRow
    required property string pickerKind
    required property int pickerStreamId
    required property var pickerItems
    required property int pickerIndex
    required property real uiScale

    required property string kind        // "sink", "source", or "stream"
    required property string title
    required property string deviceName
    required property int percent
    required property real volume
    required property bool muted
    required property color liveAccent
    required property string glyph
    property string subtitle: ""
    property string iconSource: ""
    property var streamNode: null
    property bool allowRowWheel: true
    property bool hasFx: false
    property bool fxActive: false

    signal rowActivated(int idx)
    signal pickerRequested(string kind, var streamNode)
    signal pickerDismissed()
    signal pickerItemCommitted(var item)
    signal fxToggled()

    readonly property bool rowSelected: activeRow === rowIndex
    readonly property bool pickerOpen: kind === "stream"
        ? (pickerKind === "stream" && !!streamNode && pickerStreamId === streamNode.id)
        : (pickerKind === kind)
    readonly property real clampedRatio: Math.max(0, Math.min(1, volume / Audio.maxVol))
    readonly property color effectiveAccent: muted ? Theme.red : (percent > 100 ? Theme.yellow : liveAccent)

    function adjustByStep(deltaPercent) {
        if (block.kind === "sink")
            Audio.adjustSinkVolume(deltaPercent);
        else if (block.kind === "source")
            Audio.adjustSourceVolume(deltaPercent);
        else if (block.streamNode)
            Audio.adjustStreamVolume(block.streamNode, deltaPercent);
    }

    function setAbsoluteVolume(targetVol) {
        if (block.kind === "sink")
            Audio.setSinkVolume(targetVol);
        else if (block.kind === "source")
            Audio.setSourceVolume(targetVol);
        else if (block.streamNode)
            Audio.setStreamVolume(block.streamNode, targetVol);
    }

    function toggleMute() {
        if (block.kind === "sink")
            Audio.toggleSinkMute();
        else if (block.kind === "source")
            Audio.toggleSourceMute();
        else if (block.streamNode)
            Audio.toggleStreamMute(block.streamNode);
    }

    Layout.fillWidth: true
    spacing: Math.round(6 * uiScale)

    Rectangle {
        id: rowCard
        Layout.fillWidth: true
        implicitHeight: rowCol.implicitHeight + Math.round(20 * block.uiScale)
        radius: Math.round(Theme.radius * block.uiScale)
        color: block.rowSelected ? Theme.surface : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.45)
        border.width: block.rowSelected ? 1 : 0
        border.color: block.pickerOpen ? Theme.muted : block.effectiveAccent

        Behavior on color {
            ColorAnimation { duration: Theme.animFast }
        }

        // Left selection accent bar
        Rectangle {
            visible: block.rowSelected
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
                margins: Math.round(6 * block.uiScale)
            }
            width: Math.round(3 * block.uiScale)
            radius: Math.round(2 * block.uiScale)
            color: block.pickerOpen ? Theme.muted : block.effectiveAccent
        }

        WheelHandler {
            enabled: block.allowRowWheel
            onWheel: event => {
                block.rowActivated(block.rowIndex);
                const fine = (event.modifiers & Qt.ShiftModifier) !== 0;
                const step = fine ? Config.audio.fineStepPercent : Config.audio.stepPercent;
                const dir = event.angleDelta.y > 0 ? 1 : -1;
                block.adjustByStep(dir * step);
            }
        }

        ColumnLayout {
            id: rowCol
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                leftMargin: Math.round(16 * block.uiScale)
                rightMargin: Math.round(14 * block.uiScale)
                topMargin: Math.round(10 * block.uiScale)
            }
            spacing: Math.round(8 * block.uiScale)

            // Header row: icon (mute button) + title/subtitle + device badge + percentage
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(10 * block.uiScale)

                // Clickable mute icon button (real app icon when available, Nerd Font fallback)
                Rectangle {
                    implicitWidth: Math.round(30 * block.uiScale)
                    implicitHeight: Math.round(30 * block.uiScale)
                    radius: Math.round(Theme.radius * block.uiScale)
                    color: muteHover.hovered ? Theme.bg : "transparent"

                    Image {
                        id: appIconImg
                        readonly property int iconPx: Math.round(22 * block.uiScale)
                        visible: block.iconSource !== "" && status !== Image.Error
                        anchors.centerIn: parent
                        source: block.iconSource
                        width: iconPx
                        height: iconPx
                        sourceSize.width: iconPx * 2
                        sourceSize.height: iconPx * 2
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        opacity: block.muted ? 0.35 : 1.0

                        Behavior on opacity {
                            NumberAnimation { duration: Theme.animFast }
                        }
                    }

                    // Muted corner badge over app icons so mute state stays unmistakable
                    Rectangle {
                        visible: appIconImg.visible && block.muted
                        anchors {
                            right: parent.right
                            bottom: parent.bottom
                            margins: Math.round(1 * block.uiScale)
                        }
                        width: Math.round(14 * block.uiScale)
                        height: Math.round(14 * block.uiScale)
                        radius: width / 2
                        color: Theme.bg
                        border.width: 1
                        border.color: Theme.red

                        Text {
                            anchors.centerIn: parent
                            text: "󰖁"
                            color: Theme.red
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(9 * block.uiScale)
                            }
                        }
                    }

                    Text {
                        visible: !appIconImg.visible
                        anchors.centerIn: parent
                        text: block.glyph
                        color: block.effectiveAccent
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 4) * block.uiScale)
                        }
                    }

                    HoverHandler {
                        id: muteHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: {
                            block.rowActivated(block.rowIndex);
                            block.toggleMute();
                        }
                    }
                }

                // Title + optional stream/media subtitle
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: Math.round(80 * block.uiScale)
                    spacing: Math.round(1 * block.uiScale)

                    Text {
                        Layout.fillWidth: true
                        text: block.title
                        textFormat: Text.PlainText
                        color: Theme.fg
                        elide: Text.ElideRight
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 1) * block.uiScale)
                            bold: block.rowSelected
                        }
                    }

                    Text {
                        visible: block.subtitle !== ""
                        Layout.fillWidth: true
                        text: block.subtitle
                        textFormat: Text.PlainText
                        color: Theme.muted
                        elide: Text.ElideRight
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Math.max(10, Theme.fontSizeSmall - 1) * block.uiScale)
                        }
                    }
                }

                // Clickable Klang FX bypass toggle pill (shown on devices with a DSP chain)
                Rectangle {
                    visible: block.hasFx
                    implicitWidth: fxText.implicitWidth + Math.round(14 * block.uiScale)
                    implicitHeight: Math.round(26 * block.uiScale)
                    radius: Math.round(6 * block.uiScale)
                    color: block.fxActive
                        ? (fxHover.hovered
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.28)
                            : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16))
                        : (fxHover.hovered ? Theme.bg : Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.55))
                    border.width: 1
                    border.color: block.fxActive ? Theme.accent : Theme.muted

                    Text {
                        id: fxText
                        anchors.centerIn: parent
                        text: "FX"
                        color: block.fxActive ? Theme.accent : Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Math.max(10, Theme.fontSizeSmall - 1) * block.uiScale)
                            bold: true
                            strikeout: !block.fxActive
                        }
                    }

                    HoverHandler {
                        id: fxHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: {
                            block.rowActivated(block.rowIndex);
                            block.fxToggled();
                        }
                    }
                }

                // Clickable device badge (opens contextual device / routing picker)
                Rectangle {
                    readonly property int maxBadgeW: Math.round((block.kind === "stream" ? 190 : 250) * block.uiScale)
                    Layout.maximumWidth: maxBadgeW
                    implicitWidth: Math.min(maxBadgeW, devBadgeText.implicitWidth + Math.round(34 * block.uiScale))
                    implicitHeight: Math.round(26 * block.uiScale)
                    radius: Math.round(6 * block.uiScale)
                    color: block.pickerOpen
                        ? Theme.bg
                        : (devBadgeHover.hovered ? Theme.bg : Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.65))
                    border.width: block.pickerOpen ? 1 : 0
                    border.color: Theme.accent

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: Math.round(10 * block.uiScale)
                            rightMargin: Math.round(8 * block.uiScale)
                        }
                        spacing: Math.round(6 * block.uiScale)

                        Text {
                            id: devBadgeText
                            Layout.fillWidth: true
                            text: block.deviceName
                            textFormat: Text.PlainText
                            color: block.pickerOpen ? Theme.accent : Theme.blue
                            elide: Text.ElideRight
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSizeSmall * block.uiScale)
                            }
                        }

                        Text {
                            text: block.pickerOpen ? "▴" : "▾"
                            color: block.pickerOpen ? Theme.accent : Theme.muted
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSizeSmall * block.uiScale)
                                bold: true
                            }
                        }
                    }

                    HoverHandler {
                        id: devBadgeHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: block.pickerRequested(block.kind, block.streamNode)
                    }
                }

                Text {
                    Layout.minimumWidth: Math.round(44 * block.uiScale)
                    horizontalAlignment: Text.AlignRight
                    text: block.muted ? "MUTE" : (block.percent + "%")
                    color: block.muted ? Theme.red : Theme.fg
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSize * block.uiScale)
                        bold: true
                    }
                }
            }

            // Draggable horizontal slider track
            SliderTrack {
                Layout.fillWidth: true
                implicitHeight: Math.round(22 * block.uiScale)
                uiScale: block.uiScale
                ratio: block.clampedRatio
                accentColor: block.effectiveAccent
                showThumb: !block.muted
                fillVisible: !block.muted
                trackHeight: 8
                wheelEnabled: !block.allowRowWheel

                onDragStarted: {
                    block.rowActivated(block.rowIndex);
                    block.pickerDismissed();
                }
                onValueDragged: newRatio => block.setAbsoluteVolume(newRatio * Audio.maxVol)
                onWheelStepped: (dir, fine) => {
                    block.rowActivated(block.rowIndex);
                    const step = fine ? Config.audio.fineStepPercent : Config.audio.stepPercent;
                    block.adjustByStep(dir * step);
                }
            }
        }
    }

    // Contextual expandable device picker menu (opens on Tab or badge click)
    AudioDevicePicker {
        visible: block.pickerOpen
        kind: block.kind
        streamNode: block.streamNode
        pickerItems: block.pickerItems
        pickerIndex: block.pickerIndex
        uiScale: block.uiScale
        onItemCommitted: item => block.pickerItemCommitted(item)
    }
}
