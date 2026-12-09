import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.services

PanelWindow {
    id: root

    property ShellScreen activeScreen: pickFocusedScreen()
    property bool shown: false
    property bool grabbingFocus: false

    // 0 = Output (sink), 1 = Microphone (source)
    property int activeRow: 0
    // "" = sliders focused, "sink" = output device picker open, "source" = mic device picker open
    property string pickerKind: ""
    property int pickerIndex: 0

    // Hold acceleration tracking for h/l volume keys
    property int holdRepeats: 0
    property int lastHoldKey: 0

    readonly property string monitorName: activeScreen ? activeScreen.name : ""
    readonly property real uiScale: Theme.scaleForScreen(activeScreen, monitorName)

    readonly property var pickerDevices: {
        if (pickerKind === "sink")
            return Audio.sinks;
        if (pickerKind === "source")
            return Audio.sources;
        return [];
    }

    function pickFocusedScreen() {
        const focusedName = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
        const screens = Quickshell.screens;
        if (focusedName) {
            for (let i = 0; i < screens.length; i++) {
                if (screens[i] && screens[i].name === focusedName)
                    return screens[i];
            }
        }
        return screens.length > 0 ? screens[0] : null;
    }

    function open() {
        activeScreen = pickFocusedScreen();
        activeRow = 0;
        pickerKind = "";
        pickerIndex = 0;
        holdRepeats = 0;
        lastHoldKey = 0;
        // Briefly take Exclusive focus on map so hjkl works immediately even
        // if the cursor is elsewhere, then relax to OnDemand so focusing/pasting
        // on another monitor works normally while open.
        grabbingFocus = true;
        shown = true;
        releaseFocusGrabTimer.restart();
        keyTarget.forceActiveFocus();
        Qt.callLater(() => keyTarget.forceActiveFocus());
    }

    function close() {
        releaseFocusGrabTimer.stop();
        grabbingFocus = false;
        pickerKind = "";
        holdRepeats = 0;
        lastHoldKey = 0;
        ShellState.audioOpen = false;
    }

    Timer {
        id: releaseFocusGrabTimer
        interval: 60
        repeat: false
        onTriggered: root.grabbingFocus = false
    }

    function openPicker(kind) {
        if (pickerKind === kind) {
            pickerKind = "";
            return;
        }
        activeRow = kind === "source" ? 1 : 0;
        pickerKind = kind;
        const devs = kind === "source" ? Audio.sources : Audio.sinks;
        const current = kind === "source" ? Audio.source : Audio.sink;
        let idx = 0;
        if (current) {
            for (let i = 0; i < devs.length; i++) {
                if (devs[i] && devs[i].id === current.id) {
                    idx = i;
                    break;
                }
            }
        }
        pickerIndex = idx;
    }

    function commitPickerDevice(device) {
        if (!device) {
            pickerKind = "";
            return;
        }
        if (pickerKind === "sink")
            Audio.setDefaultSink(device);
        else if (pickerKind === "source")
            Audio.setDefaultSource(device);
        pickerKind = "";
        keyTarget.forceActiveFocus();
    }

    function stepForEvent(event) {
        if (event.modifiers & Qt.ShiftModifier)
            return Math.max(1, Config.audio.fineStepPercent);

        const base = Math.max(1, Config.audio.stepPercent);
        const cap = Math.max(base, Config.audio.maxHoldStepPercent);

        if (!event.isAutoRepeat || event.key !== lastHoldKey) {
            lastHoldKey = event.key;
            holdRepeats = 0;
            return base;
        }

        holdRepeats++;
        if (holdRepeats <= 3)
            return base;
        if (holdRepeats <= 6)
            return Math.min(cap, base + 1);
        if (holdRepeats <= 10)
            return Math.min(cap, base + 3);
        return cap;
    }

    function adjustActive(delta) {
        if (activeRow === 0)
            Audio.adjustSinkVolume(delta);
        else
            Audio.adjustSourceVolume(delta);
    }

    function toggleActiveMute() {
        if (activeRow === 0)
            Audio.toggleSinkMute();
        else
            Audio.toggleSourceMute();
    }

    visible: shown
    screen: activeScreen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: !shown
        ? WlrKeyboardFocus.None
        : (grabbingFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)
    WlrLayershell.namespace: "bowerbird-audio"
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Connections {
        target: ShellState
        function onAudioOpenChanged() {
            if (ShellState.audioOpen)
                root.open();
            else {
                releaseFocusGrabTimer.stop();
                root.grabbingFocus = false;
                root.pickerKind = "";
                root.shown = false;
            }
        }
    }

    Component.onCompleted: {
        if (ShellState.audioOpen)
            open();
    }

    // Dim backdrop — click outside to dismiss
    Rectangle {
        anchors.fill: parent
        color: "#730f1018"

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    // Focus-owning keyboard controller
    Item {
        id: keyTarget
        anchors.fill: parent
        focus: root.shown

        Keys.onReleased: event => {
            if (!event.isAutoRepeat && event.key === root.lastHoldKey) {
                root.holdRepeats = 0;
                root.lastHoldKey = 0;
            }
        }

        Keys.onPressed: event => {
            const key = event.key;

            // --- Mode 1: Device Picker Open ---
            if (root.pickerKind !== "") {
                const devs = root.pickerDevices;
                if (key === Qt.Key_J || key === Qt.Key_Down) {
                    if (devs.length > 0)
                        root.pickerIndex = (root.pickerIndex + 1) % devs.length;
                    event.accepted = true;
                    return;
                }
                if (key === Qt.Key_K || key === Qt.Key_Up) {
                    if (devs.length > 0)
                        root.pickerIndex = (root.pickerIndex - 1 + devs.length) % devs.length;
                    event.accepted = true;
                    return;
                }
                if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) {
                    if (devs.length > 0 && root.pickerIndex >= 0 && root.pickerIndex < devs.length)
                        root.commitPickerDevice(devs[root.pickerIndex]);
                    else
                        root.pickerKind = "";
                    event.accepted = true;
                    return;
                }
                if (key === Qt.Key_Tab || key === Qt.Key_Backtab || key === Qt.Key_Escape || key === Qt.Key_Q) {
                    root.pickerKind = "";
                    event.accepted = true;
                    return;
                }
                event.accepted = true;
                return;
            }

            // --- Mode 2: Sliders Focused ---
            if (key === Qt.Key_J || key === Qt.Key_Down) {
                root.activeRow = (root.activeRow + 1) % 2;
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_K || key === Qt.Key_Up) {
                root.activeRow = (root.activeRow + 1) % 2;
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_H || key === Qt.Key_Left) {
                root.adjustActive(-root.stepForEvent(event));
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_L || key === Qt.Key_Right) {
                root.adjustActive(root.stepForEvent(event));
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_Space) {
                root.toggleActiveMute();
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_Tab || key === Qt.Key_Backtab) {
                root.openPicker(root.activeRow === 0 ? "sink" : "source");
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_Escape || key === Qt.Key_Q) {
                root.close();
                event.accepted = true;
                return;
            }
        }
    }

    // Centered Tokyo Night audio card
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.round(Config.audio.overlayWidth * root.uiScale)
        height: cardCol.implicitHeight + Math.round(28 * root.uiScale)
        color: Theme.bg
        radius: Math.round((Theme.radius + 4) * root.uiScale)
        border.width: 1
        border.color: root.pickerKind !== "" ? Theme.accent : Theme.muted

        Behavior on border.color {
            ColorAnimation { duration: Theme.animFast }
        }

        // Absorb clicks inside the card so they don't hit the backdrop scrim
        MouseArea {
            anchors.fill: parent
            onClicked: keyTarget.forceActiveFocus()
        }

        ColumnLayout {
            id: cardCol
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: Math.round(14 * root.uiScale)
            }
            spacing: Math.round(10 * root.uiScale)

            // Reusable inline slider + contextual device picker block
            component AudioRowBlock: ColumnLayout {
                id: block
                required property int rowIndex
                required property string kind        // "sink" or "source"
                required property string title
                required property string deviceName
                required property int percent
                required property real volume
                required property bool muted
                required property color liveAccent
                required property string glyph

                readonly property bool rowSelected: root.activeRow === rowIndex
                readonly property bool pickerOpen: root.pickerKind === kind
                readonly property real clampedRatio: Math.max(0, Math.min(1, volume / Audio.maxVol))
                readonly property color effectiveAccent: muted ? Theme.red : (percent > 100 ? Theme.yellow : liveAccent)

                Layout.fillWidth: true
                spacing: Math.round(6 * root.uiScale)

                Rectangle {
                    id: rowCard
                    Layout.fillWidth: true
                    implicitHeight: rowCol.implicitHeight + Math.round(20 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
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
                            margins: Math.round(6 * root.uiScale)
                        }
                        width: Math.round(3 * root.uiScale)
                        radius: Math.round(2 * root.uiScale)
                        color: block.pickerOpen ? Theme.muted : block.effectiveAccent
                    }

                    WheelHandler {
                        onWheel: event => {
                            root.activeRow = block.rowIndex;
                            const fine = (event.modifiers & Qt.ShiftModifier) !== 0;
                            const step = fine ? Config.audio.fineStepPercent : Config.audio.stepPercent;
                            const dir = event.angleDelta.y > 0 ? 1 : -1;
                            if (block.kind === "sink")
                                Audio.adjustSinkVolume(dir * step);
                            else
                                Audio.adjustSourceVolume(dir * step);
                        }
                    }

                    ColumnLayout {
                        id: rowCol
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            leftMargin: Math.round(16 * root.uiScale)
                            rightMargin: Math.round(14 * root.uiScale)
                            topMargin: Math.round(10 * root.uiScale)
                        }
                        spacing: Math.round(10 * root.uiScale)

                        // Header row: icon (mute button) + title + device badge + percentage
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(10 * root.uiScale)

                            // Clickable mute icon button
                            Rectangle {
                                implicitWidth: Math.round(30 * root.uiScale)
                                implicitHeight: Math.round(30 * root.uiScale)
                                radius: Math.round(Theme.radius * root.uiScale)
                                color: muteHover.hovered ? Theme.bg : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: block.glyph
                                    color: block.effectiveAccent
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round((Theme.fontSize + 4) * root.uiScale)
                                    }
                                }

                                HoverHandler {
                                    id: muteHover
                                    cursorShape: Qt.PointingHandCursor
                                }

                                TapHandler {
                                    acceptedButtons: Qt.LeftButton
                                    onTapped: {
                                        root.activeRow = block.rowIndex;
                                        if (block.kind === "sink")
                                            Audio.toggleSinkMute();
                                        else
                                            Audio.toggleSourceMute();
                                    }
                                }
                            }

                            Text {
                                text: block.title
                                color: Theme.fg
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                                    bold: block.rowSelected
                                }
                            }

                            // Clickable device badge (opens contextual device picker)
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.maximumWidth: Math.round(280 * root.uiScale)
                                implicitHeight: Math.round(26 * root.uiScale)
                                radius: Math.round(6 * root.uiScale)
                                color: block.pickerOpen
                                    ? Theme.bg
                                    : (devBadgeHover.hovered ? Theme.bg : Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.65))
                                border.width: block.pickerOpen ? 1 : 0
                                border.color: Theme.accent

                                RowLayout {
                                    anchors {
                                        fill: parent
                                        leftMargin: Math.round(10 * root.uiScale)
                                        rightMargin: Math.round(8 * root.uiScale)
                                    }
                                    spacing: Math.round(6 * root.uiScale)

                                    Text {
                                        Layout.fillWidth: true
                                        text: block.deviceName
                                        color: block.pickerOpen ? Theme.accent : Theme.blue
                                        elide: Text.ElideRight
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                        }
                                    }

                                    Text {
                                        text: block.pickerOpen ? "▴" : "▾"
                                        color: block.pickerOpen ? Theme.accent : Theme.muted
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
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
                                    onTapped: root.openPicker(block.kind)
                                }
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                Layout.minimumWidth: Math.round(44 * root.uiScale)
                                horizontalAlignment: Text.AlignRight
                                text: block.muted ? "MUTE" : (block.percent + "%")
                                color: block.muted ? Theme.red : Theme.fg
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                    bold: true
                                }
                            }
                        }

                        // Draggable horizontal slider track
                        Item {
                            id: sliderArea
                            Layout.fillWidth: true
                            implicitHeight: Math.round(22 * root.uiScale)

                            Rectangle {
                                id: sliderTrack
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    verticalCenter: parent.verticalCenter
                                }
                                height: Math.round(8 * root.uiScale)
                                radius: Math.round(4 * root.uiScale)
                                color: Theme.bg

                                Rectangle {
                                    anchors {
                                        left: parent.left
                                        top: parent.top
                                        bottom: parent.bottom
                                    }
                                    width: Math.round(parent.width * (block.muted ? 0 : block.clampedRatio))
                                    radius: parent.radius
                                    color: block.effectiveAccent

                                    Behavior on width {
                                        enabled: !sliderDrag.pressed
                                        NumberAnimation {
                                            duration: 75
                                            easing.type: Easing.OutCubic
                                        }
                                    }

                                    Behavior on color {
                                        ColorAnimation { duration: Theme.animFast }
                                    }
                                }
                            }

                            // Slider thumb knob
                            Rectangle {
                                visible: !block.muted
                                anchors.verticalCenter: sliderTrack.verticalCenter
                                x: Math.max(0, Math.min(sliderTrack.width - width,
                                    Math.round(sliderTrack.width * block.clampedRatio - width / 2)))
                                width: Math.round(14 * root.uiScale)
                                height: Math.round(14 * root.uiScale)
                                radius: Math.round(7 * root.uiScale)
                                color: Theme.fg
                                border.width: Math.round(2 * root.uiScale)
                                border.color: block.effectiveAccent

                                Behavior on x {
                                    enabled: !sliderDrag.pressed
                                    NumberAnimation {
                                        duration: 75
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }

                            MouseArea {
                                id: sliderDrag
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor

                                function applyAt(mx) {
                                    if (sliderTrack.width <= 0)
                                        return;
                                    root.activeRow = block.rowIndex;
                                    root.pickerKind = "";
                                    const ratio = Math.max(0, Math.min(1, mx / sliderTrack.width));
                                    const targetVol = ratio * Audio.maxVol;
                                    if (block.kind === "sink")
                                        Audio.setSinkVolume(targetVol);
                                    else
                                        Audio.setSourceVolume(targetVol);
                                }

                                onPressed: mouse => applyAt(mouse.x)
                                onPositionChanged: mouse => {
                                    if (pressed)
                                        applyAt(mouse.x);
                                }
                            }
                        }
                    }
                }

                // Contextual expandable device picker menu (opens on Tab or badge click)
                Rectangle {
                    visible: block.pickerOpen
                    Layout.fillWidth: true
                    Layout.leftMargin: Math.round(12 * root.uiScale)
                    implicitHeight: pickerCol.implicitHeight + Math.round(12 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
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
                            model: block.pickerOpen ? root.pickerDevices : []

                            Rectangle {
                                id: devRow
                                required property var modelData
                                required property int index

                                readonly property bool isFocused: index === root.pickerIndex
                                readonly property bool isCurrent: {
                                    const cur = block.kind === "sink" ? Audio.sink : Audio.source;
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
                                        text: devRow.isCurrent ? "●" : (devRow.isFocused ? "▸" : " ")
                                        color: devRow.isCurrent ? Theme.green : Theme.accent
                                        font {
                                            family: Theme.fontFamily
                                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                            bold: true
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: Audio.displayName(devRow.modelData, "Device")
                                        color: devRow.isCurrent ? Theme.green : (devRow.isFocused ? Theme.fg : Theme.blue)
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
                                    onTapped: root.commitPickerDevice(devRow.modelData)
                                }
                            }
                        }

                        Text {
                            visible: root.pickerDevices.length === 0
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
            }

            // Output (Headset / Speakers)
            AudioRowBlock {
                rowIndex: 0
                kind: "sink"
                title: "Output"
                deviceName: Audio.sinkName
                percent: Audio.sinkPercent
                volume: Audio.sinkVolume
                muted: Audio.sinkMuted
                liveAccent: Theme.accent
                glyph: Audio.sinkMuted || Audio.sinkPercent === 0
                    ? "󰖁"
                    : (Audio.sinkPercent < 35 ? "󰕿" : (Audio.sinkPercent < 70 ? "󰖀" : "󰕾"))
            }

            // Input (Microphone)
            AudioRowBlock {
                rowIndex: 1
                kind: "source"
                title: "Microphone"
                deviceName: Audio.sourceName
                percent: Audio.sourcePercent
                volume: Audio.sourceVolume
                muted: Audio.sourceMuted
                liveAccent: Theme.blue
                glyph: Audio.sourceMuted ? "󰍭" : "󰍬"
            }

            // Keybind hint footer
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.muted
                opacity: 0.4
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: root.pickerKind !== ""
                    ? "j/k pick · Enter switch · Tab/Esc back"
                    : "j/k select · h/l vol (⇧±1%) · Space mute · Tab devices · Esc"
                color: Theme.muted
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                }
            }
        }
    }
}
