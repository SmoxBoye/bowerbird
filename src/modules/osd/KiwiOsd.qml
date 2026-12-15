import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

PanelWindow {
    id: root

    property bool shown: false
    property string lastReason: "ceiling"

    readonly property ShellScreen targetScreen: {
        const screens = Quickshell.screens;
        const prefs = Config.bar.preferredMonitors;
        for (let p = 0; p < prefs.length; p++) {
            for (let s = 0; s < screens.length; s++) {
                if (screens[s] && screens[s].name === prefs[p])
                    return screens[s];
            }
        }
        return screens.length > 0 ? screens[0] : null;
    }

    readonly property string monitorName: targetScreen ? targetScreen.name : ""
    readonly property real uiScale: Theme.scaleForScreen(targetScreen, monitorName)

    // Normalize 0.20..1.00 ceiling into 0..1 bar fill
    readonly property real fillRatio: Math.max(0, Math.min(1, (Kiwi.ceiling - 0.20) / 0.80))

    readonly property color accentColor: {
        if (!Kiwi.enabled)
            return Theme.muted;
        if (lastReason === "flash")
            return Kiwi.flashEnabled ? Theme.yellow : Theme.muted;
        if (Kiwi.preset === "heavy")
            return Theme.accent;
        if (Kiwi.preset === "gaming")
            return Theme.blue;
        return Theme.green;
    }

    readonly property string topLabel: {
        if (!Kiwi.enabled)
            return "OFF";
        if (lastReason === "flash")
            return Kiwi.flashEnabled ? "FL+" : "FL-";
        return String(Kiwi.ceilingPercent);
    }

    readonly property string iconGlyph: {
        if (lastReason === "flash")
            return Kiwi.flashEnabled ? "󱐋" : "󱐌";
        return Kiwi.enabled ? "󰃟" : "󰃞";
    }

    visible: targetScreen !== null && (shown || card.opacity > 0.01) && !ShellState.kiwiOpen
    screen: targetScreen

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "bowerbird-kiwi-osd"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    color: "transparent"

    anchors {
        top: true
        right: true
    }

    margins {
        top: Math.round(18 * uiScale)
        right: Math.round(18 * uiScale)
    }

    implicitWidth: Math.round(52 * uiScale)
    implicitHeight: Math.round(212 * uiScale)

    Timer {
        id: hideTimer
        interval: Math.max(400, Config.kiwi.osdHideMs)
        repeat: false
        onTriggered: root.shown = false
    }

    Connections {
        target: Kiwi
        function onOsdTriggered(reason) {
            if (ShellState.kiwiOpen)
                return;
            root.lastReason = reason || "ceiling";
            root.shown = true;
            hideTimer.restart();
        }
    }

    Connections {
        target: ShellState
        function onKiwiOpenChanged() {
            if (ShellState.kiwiOpen) {
                hideTimer.stop();
                root.shown = false;
            }
        }
    }

    Rectangle {
        id: card
        anchors.fill: parent
        radius: Math.round((Theme.radius + 6) * root.uiScale)
        color: Theme.bg
        border.width: 1
        border.color: Kiwi.enabled ? root.accentColor : Theme.muted
        opacity: root.shown ? 0.96 : 0.0

        Behavior on opacity {
            NumberAnimation {
                duration: root.shown ? 100 : 220
                easing.type: Easing.OutCubic
            }
        }

        ColumnLayout {
            anchors {
                fill: parent
                topMargin: Math.round(12 * root.uiScale)
                bottomMargin: Math.round(12 * root.uiScale)
                leftMargin: Math.round(8 * root.uiScale)
                rightMargin: Math.round(8 * root.uiScale)
            }
            spacing: Math.round(10 * root.uiScale)

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.topLabel
                color: Kiwi.enabled ? Theme.fg : Theme.muted
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                    bold: true
                }
            }

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.fillHeight: true
                implicitWidth: Math.round(8 * root.uiScale)
                radius: Math.round(4 * root.uiScale)
                color: Theme.surface
                clip: true

                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }
                    height: Math.round(parent.height * (Kiwi.enabled ? root.fillRatio : 0))
                    radius: parent.radius
                    color: root.accentColor

                    Behavior on height {
                        NumberAnimation {
                            duration: 85
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.iconGlyph
                color: root.accentColor
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round((Theme.fontSize + 4) * root.uiScale)
                }
            }
        }
    }
}
