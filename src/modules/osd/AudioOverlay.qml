import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

PanelWindow {
    id: root

    property ShellScreen activeScreen: ShellState.pickFocusedScreen()
    property bool shown: false
    property bool grabbingFocus: false

    // 0 = Output (sink), 1 = Microphone (source), 2..N = playback streams
    property int activeRow: 0
    // "" = sliders focused, "sink" = output picker, "source" = mic picker, "stream" = app sink picker, "profile" = Klang profile picker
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
        if (pickerKind === "profile")
            return Klang.profiles;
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

    function open() {
        activeScreen = ShellState.pickFocusedScreen();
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
        if (kind === "profile") {
            if (!Audio.klangReady || Klang.profiles.length === 0)
                return;
            pickerKind = "profile";
            pickerStreamId = -1;
            const profs = Klang.profiles;
            let pIdx = 0;
            for (let p = 0; p < profs.length; p++) {
                if (profs[p] && (profs[p].active || profs[p].name === Klang.activeProfile)) {
                    pIdx = p;
                    break;
                }
            }
            pickerIndex = pIdx;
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
        } else if (pickerKind === "profile") {
            if (item.name)
                Klang.loadProfile(item.name);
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

    visible: shown && activeScreen !== null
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
        target: Quickshell
        function onScreensChanged() {
            if (root.shown) {
                root.activeScreen = ShellState.pickFocusedScreen();
                if (!root.activeScreen)
                    root.close();
            }
        }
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
                if (key === Qt.Key_Tab || key === Qt.Key_Backtab || key === Qt.Key_Escape || key === Qt.Key_Q
                    || (root.pickerKind === "profile" && key === Qt.Key_P)) {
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
            if (key === Qt.Key_F) {
                if (root.activeRow === 0 && Audio.sinkHasFx)
                    Audio.toggleSinkFx();
                else if (root.activeRow === 1 && Audio.sourceHasFx)
                    Audio.toggleSourceFx();
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_P) {
                if (Audio.klangReady && Klang.profiles.length > 0)
                    root.openPicker("profile", null);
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
        width: Math.min(parent.width - Math.round(32 * root.uiScale), Math.round(Config.audio.overlayWidth * root.uiScale))
        height: Math.min(parent.height - Math.round(48 * root.uiScale), cardCol.implicitHeight + Math.round(28 * root.uiScale))
        color: Theme.bg
        radius: Math.round((Theme.radius + 4) * root.uiScale)
        border.width: 1
        border.color: root.pickerKind !== "" ? Theme.accent : Theme.muted
        clip: true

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

            // Klang profile header bar (shown when klangd is connected)
            RowLayout {
                visible: Audio.klangReady && Klang.profiles.length > 0
                Layout.fillWidth: true
                spacing: Math.round(8 * root.uiScale)

                Text {
                    text: "󰓃  Klang"
                    color: Theme.accent
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                        bold: true
                    }
                }

                Text {
                    visible: !!(Klang.status && Klang.status.sample_rate > 0)
                    text: Math.round((Klang.status.sample_rate || 0) / 1000) + " kHz"
                        + ((Klang.status && Klang.status.quantum > 0) ? (" · " + Klang.status.quantum) : "")
                    color: Theme.muted
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Math.max(10, Theme.fontSizeSmall - 1) * root.uiScale)
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    id: profileBadge
                    readonly property bool pickerOpen: root.pickerKind === "profile"
                    readonly property int maxProfileW: Math.round(210 * root.uiScale)
                    Layout.maximumWidth: maxProfileW
                    implicitWidth: Math.min(maxProfileW, profileRow.implicitWidth + Math.round(18 * root.uiScale))
                    implicitHeight: Math.round(24 * root.uiScale)
                    radius: Math.round(6 * root.uiScale)
                    color: pickerOpen
                        ? Theme.surface
                        : (profileHover.hovered ? Theme.surface : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.55))
                    border.width: 1
                    border.color: pickerOpen ? Theme.accent : Theme.muted

                    RowLayout {
                        id: profileRow
                        anchors {
                            fill: parent
                            leftMargin: Math.round(9 * root.uiScale)
                            rightMargin: Math.round(8 * root.uiScale)
                        }
                        spacing: Math.round(6 * root.uiScale)

                        Text {
                            Layout.fillWidth: true
                            text: Klang.activeProfile || "default"
                            textFormat: Text.PlainText
                            color: profileBadge.pickerOpen ? Theme.accent : Theme.fg
                            elide: Text.ElideRight
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                bold: profileBadge.pickerOpen
                            }
                        }

                        Text {
                            text: profileBadge.pickerOpen ? "▴" : "▾"
                            color: profileBadge.pickerOpen ? Theme.accent : Theme.muted
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                bold: true
                            }
                        }
                    }

                    HoverHandler {
                        id: profileHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: root.openPicker("profile", null)
                    }
                }
            }

            AudioDevicePicker {
                visible: root.pickerKind === "profile"
                kind: "profile"
                pickerItems: root.pickerItems
                pickerIndex: root.pickerIndex
                uiScale: root.uiScale
                Layout.leftMargin: 0
                onItemCommitted: item => root.commitPickerItem(item)
            }

            // Output (Headset / Speakers)
            AudioRowBlock {
                rowIndex: 0
                activeRow: root.activeRow
                pickerKind: root.pickerKind
                pickerStreamId: root.pickerStreamId
                pickerItems: root.pickerItems
                pickerIndex: root.pickerIndex
                uiScale: root.uiScale
                kind: "sink"
                title: "Output"
                deviceName: Audio.sinkName
                percent: Audio.sinkPercent
                volume: Audio.sinkVolume
                muted: Audio.sinkMuted
                hasFx: Audio.sinkHasFx
                fxActive: Audio.sinkFxActive
                liveAccent: Theme.accent
                glyph: Audio.sinkMuted || Audio.sinkPercent === 0
                    ? "󰖁"
                    : (Audio.sinkPercent < 35 ? "󰕿" : (Audio.sinkPercent < 70 ? "󰖀" : "󰕾"))
                onRowActivated: idx => root.activeRow = idx
                onPickerRequested: (k, st) => root.openPicker(k, st)
                onPickerDismissed: root.closePicker()
                onPickerItemCommitted: item => root.commitPickerItem(item)
                onFxToggled: Audio.toggleSinkFx()
            }

            // Input (Microphone)
            AudioRowBlock {
                rowIndex: 1
                activeRow: root.activeRow
                pickerKind: root.pickerKind
                pickerStreamId: root.pickerStreamId
                pickerItems: root.pickerItems
                pickerIndex: root.pickerIndex
                uiScale: root.uiScale
                kind: "source"
                title: "Microphone"
                deviceName: Audio.sourceName
                percent: Audio.sourcePercent
                volume: Audio.sourceVolume
                muted: Audio.sourceMuted
                hasFx: Audio.sourceHasFx
                fxActive: Audio.sourceFxActive
                liveAccent: Theme.blue
                glyph: Audio.sourceMuted ? "󰍭" : "󰍬"
                onRowActivated: idx => root.activeRow = idx
                onPickerRequested: (k, st) => root.openPicker(k, st)
                onPickerDismissed: root.closePicker()
                onPickerItemCommitted: item => root.commitPickerItem(item)
                onFxToggled: Audio.toggleSourceFx()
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
                    Math.max(120 * root.uiScale, Math.min(420 * root.uiScale, root.activeScreen ? root.activeScreen.height - Math.round(320 * root.uiScale) : 420))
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
                                activeRow: root.activeRow
                                pickerKind: root.pickerKind
                                pickerStreamId: root.pickerStreamId
                                pickerItems: root.pickerItems
                                pickerIndex: root.pickerIndex
                                uiScale: root.uiScale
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
                                onRowActivated: idx => root.activeRow = idx
                                onPickerRequested: (k, st) => root.openPicker(k, st)
                                onPickerDismissed: root.closePicker()
                                onPickerItemCommitted: item => root.commitPickerItem(item)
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
                    : (root.pickerKind === "profile"
                        ? "j/k pick · Enter load profile · Tab/Esc back"
                        : (root.pickerKind !== ""
                            ? "j/k pick · Enter switch · Tab/Esc back"
                            : ("j/k select · h/l vol (⇧±1%) · Space mute"
                                + ((Audio.sinkHasFx || Audio.sourceHasFx) ? " · f fx" : "")
                                + ((Audio.klangReady && Klang.profiles.length > 0) ? " · p profile" : "")
                                + " · Tab devices · Esc")))
                color: Theme.muted
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                }
            }
        }
    }
}
