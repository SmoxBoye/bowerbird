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

    // 0 = Output (sink), 1 = Microphone (source), 2..N = playback streams
    property int activeRow: 0
    // "" = sliders focused, "sink" = output picker, "source" = mic picker, "stream" = app sink picker
    property string pickerKind: ""
    property int pickerStreamId: -1
    property int pickerIndex: 0

    // Hold acceleration tracking for h/l volume keys
    property int holdRepeats: 0
    property int lastHoldKey: 0

    readonly property string monitorName: activeScreen ? activeScreen.name : ""
    readonly property real uiScale: Theme.scaleForScreen(activeScreen, monitorName)
    readonly property int totalRows: 2 + Audio.playbackStreams.length

    readonly property var pickerItems: {
        if (pickerKind === "sink")
            return Audio.sinks;
        if (pickerKind === "source")
            return Audio.sources;
        if (pickerKind === "stream")
            return Audio.sinks.concat([{ __followDefault: true }]);
        return [];
    }

    function streamForRow(rowIdx) {
        const idx = rowIdx - 2;
        const list = Audio.playbackStreams;
        if (idx < 0 || idx >= list.length)
            return null;
        return list[idx];
    }

    function streamById(id) {
        if (id < 0)
            return null;
        const list = Audio.playbackStreams;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].id === id)
                return list[i];
        }
        return null;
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
        pickerStreamId = -1;
        pickerIndex = 0;
        holdRepeats = 0;
        lastHoldKey = 0;
        appsFlickable.contentY = 0;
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
        pickerStreamId = -1;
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

    function closePicker() {
        pickerKind = "";
        pickerStreamId = -1;
    }

    function ensureActiveAppVisible() {
        if (!appsFlickable || Audio.playbackStreams.length === 0)
            return;
        if (activeRow < 2) {
            appsFlickable.contentY = 0;
            return;
        }
        const idx = activeRow - 2;
        const item = streamRepeater.itemAt(idx);
        if (!item)
            return;
        const maxScroll = Math.max(0, appsFlickable.contentHeight - appsFlickable.height);
        if (maxScroll <= 0) {
            appsFlickable.contentY = 0;
            return;
        }
        const top = item.y;
        const bottom = item.y + item.height;
        if (item.height > appsFlickable.height && pickerKind === "stream" && pickerStreamId >= 0) {
            const rowStep = Math.round(37 * uiScale);
            const focusTop = top + Math.round(78 * uiScale) + pickerIndex * rowStep;
            const focusBottom = focusTop + rowStep;
            if (focusTop < appsFlickable.contentY)
                appsFlickable.contentY = Math.max(0, focusTop);
            else if (focusBottom > appsFlickable.contentY + appsFlickable.height)
                appsFlickable.contentY = Math.min(maxScroll, focusBottom - appsFlickable.height);
        } else if (top < appsFlickable.contentY) {
            appsFlickable.contentY = Math.max(0, top);
        } else if (bottom > appsFlickable.contentY + appsFlickable.height) {
            appsFlickable.contentY = Math.min(maxScroll, bottom - appsFlickable.height);
        }
    }

    function openPicker(kind, streamNode) {
        if (kind === "stream") {
            if (!streamNode)
                return;
            if (pickerKind === "stream" && pickerStreamId === streamNode.id) {
                closePicker();
                return;
            }
            const list = Audio.playbackStreams;
            for (let i = 0; i < list.length; i++) {
                if (list[i] && list[i].id === streamNode.id) {
                    activeRow = 2 + i;
                    break;
                }
            }
            pickerKind = "stream";
            pickerStreamId = streamNode.id;
            const currentSink = Audio.streamSink(streamNode);
            const devs = Audio.sinks;
            let idx = 0;
            if (currentSink) {
                for (let j = 0; j < devs.length; j++) {
                    if (devs[j] && devs[j].id === currentSink.id) {
                        idx = j;
                        break;
                    }
                }
            }
            pickerIndex = idx;
            Qt.callLater(ensureActiveAppVisible);
            return;
        }

        if (pickerKind === kind) {
            closePicker();
            return;
        }
        activeRow = kind === "source" ? 1 : 0;
        pickerKind = kind;
        pickerStreamId = -1;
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

    function commitPickerItem(item) {
        if (!item) {
            closePicker();
            return;
        }
        if (pickerKind === "sink") {
            Audio.setDefaultSink(item);
        } else if (pickerKind === "source") {
            Audio.setDefaultSource(item);
        } else if (pickerKind === "stream") {
            const st = streamById(pickerStreamId);
            if (st) {
                if (item.__followDefault)
                    Audio.resetStreamSink(st);
                else
                    Audio.moveStreamToSink(st, item);
            }
        }
        closePicker();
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
        else if (activeRow === 1)
            Audio.adjustSourceVolume(delta);
        else {
            const st = streamForRow(activeRow);
            if (st)
                Audio.adjustStreamVolume(st, delta);
        }
    }

    function toggleActiveMute() {
        if (activeRow === 0)
            Audio.toggleSinkMute();
        else if (activeRow === 1)
            Audio.toggleSourceMute();
        else {
            const st = streamForRow(activeRow);
            if (st)
                Audio.toggleStreamMute(st);
        }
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
                root.closePicker();
                root.shown = false;
            }
        }
    }

    Connections {
        target: Audio
        function onPlaybackStreamsChanged() {
            if (root.activeRow >= root.totalRows)
                root.activeRow = Math.max(0, root.totalRows - 1);
            if (root.pickerKind === "stream" && !root.streamById(root.pickerStreamId))
                root.closePicker();
            if (root.pickerKind !== "" && root.pickerIndex >= root.pickerItems.length)
                root.pickerIndex = Math.max(0, root.pickerItems.length - 1);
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
                const items = root.pickerItems;
                if (key === Qt.Key_J || key === Qt.Key_Down) {
                    if (items.length > 0)
                        root.pickerIndex = (root.pickerIndex + 1) % items.length;
                    if (root.pickerKind === "stream")
                        Qt.callLater(root.ensureActiveAppVisible);
                    event.accepted = true;
                    return;
                }
                if (key === Qt.Key_K || key === Qt.Key_Up) {
                    if (items.length > 0)
                        root.pickerIndex = (root.pickerIndex - 1 + items.length) % items.length;
                    if (root.pickerKind === "stream")
                        Qt.callLater(root.ensureActiveAppVisible);
                    event.accepted = true;
                    return;
                }
                if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) {
                    if (items.length > 0 && root.pickerIndex >= 0 && root.pickerIndex < items.length)
                        root.commitPickerItem(items[root.pickerIndex]);
                    else
                        root.closePicker();
                    event.accepted = true;
                    return;
                }
                if (key === Qt.Key_Tab || key === Qt.Key_Backtab || key === Qt.Key_Escape || key === Qt.Key_Q) {
                    root.closePicker();
                    event.accepted = true;
                    return;
                }
                event.accepted = true;
                return;
            }

            // --- Mode 2: Sliders Focused ---
            if (key === Qt.Key_J || key === Qt.Key_Down) {
                root.activeRow = (root.activeRow + 1) % root.totalRows;
                Qt.callLater(root.ensureActiveAppVisible);
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_K || key === Qt.Key_Up) {
                root.activeRow = (root.activeRow - 1 + root.totalRows) % root.totalRows;
                Qt.callLater(root.ensureActiveAppVisible);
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
                if (root.activeRow === 0)
                    root.openPicker("sink", null);
                else if (root.activeRow === 1)
                    root.openPicker("source", null);
                else
                    root.openPicker("stream", root.streamForRow(root.activeRow));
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

                readonly property bool rowSelected: root.activeRow === rowIndex
                readonly property bool pickerOpen: kind === "stream"
                    ? (root.pickerKind === "stream" && !!streamNode && root.pickerStreamId === streamNode.id)
                    : (root.pickerKind === kind)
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
                        enabled: block.allowRowWheel
                        onWheel: event => {
                            root.activeRow = block.rowIndex;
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
                            leftMargin: Math.round(16 * root.uiScale)
                            rightMargin: Math.round(14 * root.uiScale)
                            topMargin: Math.round(10 * root.uiScale)
                        }
                        spacing: Math.round(8 * root.uiScale)

                        // Header row: icon (mute button) + title/subtitle + device badge + percentage
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(10 * root.uiScale)

                            // Clickable mute icon button (real app icon when available, Nerd Font fallback)
                            Rectangle {
                                implicitWidth: Math.round(30 * root.uiScale)
                                implicitHeight: Math.round(30 * root.uiScale)
                                radius: Math.round(Theme.radius * root.uiScale)
                                color: muteHover.hovered ? Theme.bg : "transparent"

                                Image {
                                    id: appIconImg
                                    readonly property int iconPx: Math.round(22 * root.uiScale)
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
                                        margins: Math.round(1 * root.uiScale)
                                    }
                                    width: Math.round(14 * root.uiScale)
                                    height: Math.round(14 * root.uiScale)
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
                                            pixelSize: Math.round(9 * root.uiScale)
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
                                        block.toggleMute();
                                    }
                                }
                            }

                            // Title + optional stream/media subtitle
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: Math.round(80 * root.uiScale)
                                spacing: Math.round(1 * root.uiScale)

                                Text {
                                    Layout.fillWidth: true
                                    text: block.title
                                    color: Theme.fg
                                    elide: Text.ElideRight
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                                        bold: block.rowSelected
                                    }
                                }

                                Text {
                                    visible: block.subtitle !== ""
                                    Layout.fillWidth: true
                                    text: block.subtitle
                                    color: Theme.muted
                                    elide: Text.ElideRight
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round(Math.max(10, Theme.fontSizeSmall - 1) * root.uiScale)
                                    }
                                }
                            }

                            // Clickable device badge (opens contextual device / routing picker)
                            Rectangle {
                                readonly property int maxBadgeW: Math.round((block.kind === "stream" ? 190 : 250) * root.uiScale)
                                Layout.maximumWidth: maxBadgeW
                                implicitWidth: Math.min(maxBadgeW, devBadgeText.implicitWidth + Math.round(34 * root.uiScale))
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
                                        id: devBadgeText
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
                                    onTapped: root.openPicker(block.kind, block.streamNode)
                                }
                            }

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

                            // Always allow wheel volume adjust directly on the slider track
                            WheelHandler {
                                enabled: !block.allowRowWheel
                                onWheel: event => {
                                    root.activeRow = block.rowIndex;
                                    const fine = (event.modifiers & Qt.ShiftModifier) !== 0;
                                    const step = fine ? Config.audio.fineStepPercent : Config.audio.stepPercent;
                                    const dir = event.angleDelta.y > 0 ? 1 : -1;
                                    block.adjustByStep(dir * step);
                                }
                            }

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
                                    root.closePicker();
                                    const ratio = Math.max(0, Math.min(1, mx / sliderTrack.width));
                                    block.setAbsoluteVolume(ratio * Audio.maxVol);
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
                            model: block.pickerOpen ? root.pickerItems : []

                            Rectangle {
                                id: devRow
                                required property var modelData
                                required property int index

                                readonly property bool isFollowDefault: !!(modelData && modelData.__followDefault)
                                readonly property bool isFocused: index === root.pickerIndex
                                readonly property bool isCurrent: {
                                    if (isFollowDefault)
                                        return false;
                                    const cur = block.kind === "sink"
                                        ? Audio.sink
                                        : (block.kind === "source" ? Audio.source : Audio.streamSink(block.streamNode));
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
                                    onTapped: root.commitPickerItem(devRow.modelData)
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

            // Applications divider (hidden when no active playback streams)
            RowLayout {
                visible: Audio.playbackStreams.length > 0
                Layout.fillWidth: true
                Layout.topMargin: Math.round(2 * root.uiScale)
                spacing: Math.round(8 * root.uiScale)

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.muted
                    opacity: 0.35
                }

                Text {
                    text: "Applications"
                    color: Theme.muted
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                        bold: true
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.muted
                    opacity: 0.35
                }
            }

            // Scrollable per-program playback streams
            Item {
                visible: Audio.playbackStreams.length > 0
                Layout.fillWidth: true
                readonly property int maxScrollHeight: Math.round(
                    Math.min(420 * root.uiScale, root.activeScreen ? root.activeScreen.height * 0.52 : 420)
                )
                Layout.preferredHeight: Math.min(appsCol.implicitHeight, maxScrollHeight)

                Flickable {
                    id: appsFlickable
                    anchors.fill: parent
                    clip: true
                    contentWidth: width
                    contentHeight: appsCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    interactive: contentHeight > height

                    ColumnLayout {
                        id: appsCol
                        width: appsFlickable.width - (appsFlickable.interactive ? Math.round(8 * root.uiScale) : 0)
                        spacing: Math.round(8 * root.uiScale)

                        Repeater {
                            id: streamRepeater
                            model: Audio.playbackStreams

                            AudioRowBlock {
                                required property var modelData
                                required property int index

                                rowIndex: 2 + index
                                kind: "stream"
                                streamNode: modelData
                                title: Audio.streamAppName(modelData)
                                subtitle: Audio.streamSubtitle(modelData)
                                iconSource: Audio.streamIcon(modelData)
                                deviceName: Audio.streamSinkName(modelData)
                                volume: (modelData && modelData.ready && modelData.audio && !isNaN(modelData.audio.volume))
                                    ? Math.max(0, modelData.audio.volume)
                                    : 0
                                percent: Math.round(volume * 100)
                                muted: !!(modelData && modelData.ready && modelData.audio && modelData.audio.muted)
                                liveAccent: Theme.green
                                glyph: muted ? "󰖁" : "󰎆"
                                allowRowWheel: !appsFlickable.interactive
                            }
                        }
                    }
                }

                // Subtle scroll indicator when stream list overflows
                Rectangle {
                    visible: appsFlickable.interactive && appsFlickable.contentHeight > 0
                    anchors {
                        right: parent.right
                        rightMargin: Math.round(1 * root.uiScale)
                    }
                    y: Math.round(appsFlickable.visibleArea.yPosition * appsFlickable.height)
                    width: Math.round(3 * root.uiScale)
                    height: Math.max(Math.round(20 * root.uiScale), Math.round(appsFlickable.visibleArea.heightRatio * appsFlickable.height))
                    radius: width / 2
                    color: Theme.muted
                    opacity: 0.75
                }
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
                text: root.pickerKind === "stream"
                    ? "j/k pick · Enter route app · Tab/Esc back"
                    : (root.pickerKind !== ""
                        ? "j/k pick · Enter switch · Tab/Esc back"
                        : "j/k select · h/l vol (⇧±1%) · Space mute · Tab devices · Esc")
                color: Theme.muted
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                }
            }
        }
    }
}
