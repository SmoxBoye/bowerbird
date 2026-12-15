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

    // Rows:
    //  0 = Max Ceiling
    //  1 = Aggressiveness (knee onset & pupil guard)
    //  2 = Floater / Area Selectivity
    //  3 = Micro-Contrast
    //  4 = Flashbang Guard Strength (Space toggles Flashbang Guard on/off)
    //  5 = Flash Release Time
    property int activeRow: 0
    readonly property int totalRows: 6

    readonly property string monitorName: activeScreen ? activeScreen.name : ""
    readonly property real uiScale: Theme.scaleForScreen(activeScreen, monitorName)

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
        grabbingFocus = true;
        shown = true;
        Kiwi.refresh();
        releaseFocusGrabTimer.restart();
        keyTarget.forceActiveFocus();
        Qt.callLater(() => keyTarget.forceActiveFocus());
    }

    function close() {
        releaseFocusGrabTimer.stop();
        grabbingFocus = false;
        ShellState.kiwiOpen = false;
    }

    function adjustRow(rowIdx, dir, fine) {
        const step = fine ? Config.kiwi.fineStep : Config.kiwi.step;
        if (rowIdx === 0)
            Kiwi.setCeiling(Kiwi.ceiling + dir * step, false);
        else if (rowIdx === 1)
            Kiwi.setAggressiveness(Kiwi.aggressiveness + dir * step);
        else if (rowIdx === 2)
            Kiwi.setAreaSensitivity(Kiwi.areaSensitivity + dir * step);
        else if (rowIdx === 3)
            Kiwi.setMicroContrast(Kiwi.microContrast + dir * step);
        else if (rowIdx === 4)
            Kiwi.setFlashStrength(Kiwi.flashStrength + dir * step);
        else if (rowIdx === 5)
            Kiwi.setFlashReleaseMs(Kiwi.flashReleaseMs + dir * (fine ? 50 : 150));
    }

    Timer {
        id: releaseFocusGrabTimer
        interval: 60
        repeat: false
        onTriggered: root.grabbingFocus = false
    }

    visible: shown
    screen: activeScreen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: !shown
        ? WlrKeyboardFocus.None
        : (grabbingFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)
    WlrLayershell.namespace: "bowerbird-kiwi"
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
        function onKiwiOpenChanged() {
            if (ShellState.kiwiOpen)
                root.open();
            else {
                releaseFocusGrabTimer.stop();
                root.grabbingFocus = false;
                root.shown = false;
            }
        }
    }

    Component.onCompleted: {
        if (ShellState.kiwiOpen)
            open();
    }

    // Almost-transparent click-catcher backdrop so you can see the real webpage
    // or game behind the card react live as you drag sliders!
    Rectangle {
        anchors.fill: parent
        color: "#180f1018"

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    Item {
        id: keyTarget
        anchors.fill: parent
        focus: root.shown

        Keys.onPressed: event => {
            const key = event.key;
            const fine = (event.modifiers & Qt.ShiftModifier) !== 0;

            if (key === Qt.Key_J || key === Qt.Key_Down) {
                root.activeRow = (root.activeRow + 1) % root.totalRows;
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_K || key === Qt.Key_Up) {
                root.activeRow = (root.activeRow - 1 + root.totalRows) % root.totalRows;
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_H || key === Qt.Key_Left) {
                root.adjustRow(root.activeRow, -1, fine);
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_L || key === Qt.Key_Right) {
                root.adjustRow(root.activeRow, 1, fine);
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_Space) {
                if (root.activeRow >= 4)
                    Kiwi.toggleFlash(false);
                else
                    Kiwi.toggle(false);
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_1) {
                Kiwi.setPreset("gaming", false);
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_2) {
                Kiwi.setPreset("balanced", false);
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_3) {
                Kiwi.setPreset("heavy", false);
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_R) {
                Kiwi.resetPreset(false);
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

    // Reusable Tokyo Night slider row
    component KiwiSliderRow: Rectangle {
        id: rowCard
        required property int rowIndex
        required property string title
        required property string subtitle
        required property string valueLabel
        required property real ratio
        required property color accent
        property bool dimmed: false
        property bool showToggleBadge: false
        property bool toggleChecked: false

        signal valueRequested(real newRatio)
        signal stepRequested(int dir, bool fine)
        signal toggleBadgeClicked()

        readonly property bool selected: root.activeRow === rowIndex

        Layout.fillWidth: true
        implicitHeight: rowCol.implicitHeight + Math.round(16 * root.uiScale)
        radius: Math.round(Theme.radius * root.uiScale)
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
                margins: Math.round(5 * root.uiScale)
            }
            width: Math.round(3 * root.uiScale)
            radius: Math.round(2 * root.uiScale)
            color: rowCard.dimmed ? Theme.muted : rowCard.accent
        }

        WheelHandler {
            onWheel: event => {
                root.activeRow = rowCard.rowIndex;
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
                leftMargin: Math.round(14 * root.uiScale)
                rightMargin: Math.round(12 * root.uiScale)
                topMargin: Math.round(8 * root.uiScale)
            }
            spacing: Math.round(6 * root.uiScale)

            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(8 * root.uiScale)

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(1 * root.uiScale)

                    Text {
                        Layout.fillWidth: true
                        text: rowCard.title
                        color: Theme.fg
                        elide: Text.ElideRight
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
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
                            pixelSize: Math.round(Math.max(10, Theme.fontSizeSmall - 1) * root.uiScale)
                        }
                    }
                }

                // Optional inline toggle pill (used for Flashbang Guard On/Off)
                Rectangle {
                    visible: rowCard.showToggleBadge
                    implicitWidth: badgeText.implicitWidth + Math.round(14 * root.uiScale)
                    implicitHeight: Math.round(22 * root.uiScale)
                    radius: Math.round(6 * root.uiScale)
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
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                            bold: true
                        }
                    }

                    HoverHandler {
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: {
                            root.activeRow = rowCard.rowIndex;
                            rowCard.toggleBadgeClicked();
                        }
                    }
                }

                Text {
                    Layout.minimumWidth: Math.round(52 * root.uiScale)
                    horizontalAlignment: Text.AlignRight
                    text: rowCard.valueLabel
                    color: rowCard.dimmed ? Theme.muted : Theme.fg
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        bold: true
                    }
                }
            }

            Item {
                id: sliderArea
                Layout.fillWidth: true
                implicitHeight: Math.round(18 * root.uiScale)

                Rectangle {
                    id: track
                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    height: Math.round(7 * root.uiScale)
                    radius: Math.round(4 * root.uiScale)
                    color: Theme.bg

                    Rectangle {
                        anchors {
                            left: parent.left
                            top: parent.top
                            bottom: parent.bottom
                        }
                        width: Math.round(parent.width * Math.max(0, Math.min(1, rowCard.ratio)))
                        radius: parent.radius
                        color: rowCard.dimmed ? Theme.muted : rowCard.accent

                        Behavior on width {
                            enabled: !dragArea.pressed
                            NumberAnimation {
                                duration: 75
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.verticalCenter: track.verticalCenter
                    x: Math.max(0, Math.min(track.width - width,
                        Math.round(track.width * Math.max(0, Math.min(1, rowCard.ratio)) - width / 2)))
                    width: Math.round(14 * root.uiScale)
                    height: Math.round(14 * root.uiScale)
                    radius: width / 2
                    color: rowCard.dimmed ? Theme.muted : Theme.fg
                    border.width: 2
                    border.color: rowCard.dimmed ? Theme.bg : rowCard.accent
                }

                MouseArea {
                    id: dragArea
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor

                    function updateFromX(mx) {
                        if (track.width <= 0)
                            return;
                        const r = Math.max(0, Math.min(1, mx / track.width));
                        rowCard.valueRequested(r);
                    }

                    onPressed: mouse => {
                        root.activeRow = rowCard.rowIndex;
                        keyTarget.forceActiveFocus();
                        updateFromX(mouse.x);
                    }
                    onPositionChanged: mouse => {
                        if (pressed)
                            updateFromX(mouse.x);
                    }
                }
            }
        }
    }

    // Centered Tokyo Night Kiwi control card
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.round(Config.kiwi.overlayWidth * root.uiScale)
        height: cardCol.implicitHeight + Math.round(28 * root.uiScale)
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.96)
        radius: Math.round((Theme.radius + 4) * root.uiScale)
        border.width: 1
        border.color: Kiwi.enabled ? Theme.green : Theme.muted

        Behavior on border.color {
            ColorAnimation { duration: Theme.animFast }
        }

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

            // Header: title + master toggle + presets
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(8 * root.uiScale)

                Text {
                    text: Kiwi.enabled ? "󰃟" : "󰃞"
                    color: Kiwi.enabled ? Theme.green : Theme.muted
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 5) * root.uiScale)
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        text: "Kiwi"
                        color: Theme.blue
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
                            bold: true
                        }
                    }

                    Text {
                        text: Kiwi.available
                            ? "Adaptive Highlight & Flashbang Guard"
                            : "Plugin not loaded (enable programs.bowerbird.kiwi)"
                        color: Kiwi.available ? Theme.muted : Theme.red
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Math.max(10, Theme.fontSizeSmall - 1) * root.uiScale)
                        }
                    }
                }

                // Master On/Off toggle button
                Rectangle {
                    implicitWidth: masterLbl.implicitWidth + Math.round(18 * root.uiScale)
                    implicitHeight: Math.round(28 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: Kiwi.enabled
                        ? Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.22)
                        : Theme.surface
                    border.width: 1
                    border.color: Kiwi.enabled ? Theme.green : Theme.muted

                    Text {
                        id: masterLbl
                        anchors.centerIn: parent
                        text: Kiwi.enabled ? "ACTIVE" : "OFF"
                        color: Kiwi.enabled ? Theme.green : Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                            bold: true
                        }
                    }

                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: Kiwi.toggle(false)
                    }
                }
            }

            // Preset selector row
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(6 * root.uiScale)

                Repeater {
                    model: [
                        { id: "gaming", label: "1  Gaming", color: Theme.blue },
                        { id: "balanced", label: "2  Balanced", color: Theme.green },
                        { id: "heavy", label: "3  Heavy", color: Theme.accent }
                    ]

                    Rectangle {
                        id: presetBtn
                        required property var modelData
                        readonly property bool isCurrent: Kiwi.preset === modelData.id

                        Layout.fillWidth: true
                        implicitHeight: Math.round(28 * root.uiScale)
                        radius: Math.round(Theme.radius * root.uiScale)
                        color: isCurrent
                            ? Qt.rgba(modelData.color.r, modelData.color.g, modelData.color.b, 0.22)
                            : (presetHover.hovered ? Theme.surface : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.5))
                        border.width: 1
                        border.color: isCurrent ? modelData.color : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: presetBtn.modelData.label
                            color: presetBtn.isCurrent ? presetBtn.modelData.color : Theme.fg
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                bold: presetBtn.isCurrent
                            }
                        }

                        HoverHandler {
                            id: presetHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        TapHandler {
                            acceptedButtons: Qt.LeftButton
                            onTapped: Kiwi.setPreset(presetBtn.modelData.id, false)
                        }
                    }
                }

                Rectangle {
                    implicitWidth: Math.round(32 * root.uiScale)
                    implicitHeight: Math.round(28 * root.uiScale)
                    radius: Math.round(Theme.radius * root.uiScale)
                    color: resetHover.hovered ? Theme.surface : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.5)

                    Text {
                        anchors.centerIn: parent
                        text: "󰑓"
                        color: Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                        }
                    }

                    HoverHandler {
                        id: resetHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: Kiwi.resetPreset(false)
                    }
                }
            }

            // Section 1: Steady Highlight Dampening
            Text {
                text: "HIGHLIGHT DAMPENING"
                color: Theme.muted
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Math.max(9, Theme.fontSizeSmall - 2) * root.uiScale)
                    bold: true
                    letterSpacing: 1.0
                }
            }

            KiwiSliderRow {
                rowIndex: 0
                title: "Max Ceiling"
                subtitle: "Peak brightness cap for white pages & bright skies"
                valueLabel: Kiwi.ceilingPercent + "%"
                ratio: (Kiwi.ceiling - 0.20) / 0.80
                accent: Theme.green
                dimmed: !Kiwi.enabled
                onValueRequested: r => Kiwi.setCeiling(0.20 + r * 0.80, false)
                onStepRequested: (dir, fine) => root.adjustRow(0, dir, fine)
            }

            KiwiSliderRow {
                rowIndex: 1
                title: "Light Sensitivity"
                subtitle: "How early Kiwi fades in as total screen light rises"
                valueLabel: Kiwi.aggressivenessPercent + "%"
                ratio: Kiwi.aggressiveness
                accent: Theme.accent
                dimmed: !Kiwi.enabled
                onValueRequested: r => Kiwi.setAggressiveness(r)
                onStepRequested: (dir, fine) => root.adjustRow(1, dir, fine)
            }

            KiwiSliderRow {
                rowIndex: 2
                title: "Shadow Protection"
                subtitle: "Keep dark sidebars & shadows lifted while taming whites"
                valueLabel: Kiwi.areaSensitivityPercent + "%"
                ratio: Kiwi.areaSensitivity
                accent: Theme.blue
                dimmed: !Kiwi.enabled
                onValueRequested: r => Kiwi.setAreaSensitivity(r)
                onStepRequested: (dir, fine) => root.adjustRow(2, dir, fine)
            }

            KiwiSliderRow {
                rowIndex: 3
                title: "Micro-Contrast"
                subtitle: "Keep dark text strokes & snow/cloud detail sharp"
                valueLabel: Kiwi.microContrastPercent + "%"
                ratio: Kiwi.microContrast
                accent: Theme.blue
                dimmed: !Kiwi.enabled
                onValueRequested: r => Kiwi.setMicroContrast(r)
                onStepRequested: (dir, fine) => root.adjustRow(3, dir, fine)
            }

            // Section 2: Independent Flashbang Protection
            Text {
                Layout.topMargin: Math.round(2 * root.uiScale)
                text: "FLASHBANG PROTECTION (TEMPORAL PASS)"
                color: Theme.muted
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Math.max(9, Theme.fontSizeSmall - 2) * root.uiScale)
                    bold: true
                    letterSpacing: 1.0
                }
            }

            KiwiSliderRow {
                rowIndex: 4
                title: "Flash Clamp Strength"
                subtitle: "Frame-1 clamp on white page loads & in-game explosions"
                valueLabel: Kiwi.flashEnabled ? (Kiwi.flashStrengthPercent + "%") : "OFF"
                ratio: Kiwi.flashStrength
                accent: Theme.yellow
                dimmed: !Kiwi.enabled || !Kiwi.flashEnabled
                showToggleBadge: true
                toggleChecked: Kiwi.flashEnabled
                onToggleBadgeClicked: Kiwi.toggleFlash(false)
                onValueRequested: r => Kiwi.setFlashStrength(r)
                onStepRequested: (dir, fine) => root.adjustRow(4, dir, fine)
            }

            KiwiSliderRow {
                rowIndex: 5
                title: "Flash Release"
                subtitle: "How gently brightness recovers after a sudden spike"
                valueLabel: (Kiwi.flashReleaseMs / 1000).toFixed(2) + "s"
                ratio: (Kiwi.flashReleaseMs - 200) / 3800
                accent: Theme.yellow
                dimmed: !Kiwi.enabled || !Kiwi.flashEnabled
                onValueRequested: r => Kiwi.setFlashReleaseMs(200 + r * 3800)
                onStepRequested: (dir, fine) => root.adjustRow(5, dir, fine)
            }

            // Live telemetry + keyboard hint footer
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.round(28 * root.uiScale)
                radius: Math.round(Theme.radius * root.uiScale)
                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.55)

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: Math.round(10 * root.uiScale)
                        rightMargin: Math.round(10 * root.uiScale)
                    }
                    spacing: Math.round(12 * root.uiScale)

                    Text {
                        text: "APL " + Math.round(Kiwi.globalApl * 100) + "%"
                        color: Theme.blue
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                            bold: true
                        }
                    }

                    Text {
                        text: "Cut -" + Math.round(Kiwi.avgReduction * 100) + "%"
                        color: Theme.green
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                            bold: true
                        }
                    }

                    Text {
                        text: "Flash " + Math.round(Kiwi.peakFlash * 100) + "%"
                        color: Kiwi.peakFlash > 0.12 ? Theme.yellow : Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                            bold: Kiwi.peakFlash > 0.12
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "hjkl • Space • 1-3 • Esc"
                        color: Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Math.max(9, Theme.fontSizeSmall - 1) * root.uiScale)
                        }
                    }
                }
            }
        }
    }
}
