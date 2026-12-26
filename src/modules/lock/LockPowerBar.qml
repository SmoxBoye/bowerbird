import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config

ColumnLayout {
    id: root

    property real uiScale: 1.0
    property string hintText: ""

    visible: Config.lock.showPowerActions
    spacing: Math.round(6 * uiScale)

    function _toCmd(listProp) {
        const out = [];
        if (!listProp)
            return out;
        for (let i = 0; i < listProp.length; i++)
            out.push(String(listProp[i]));
        return out;
    }

    function _runCommand(cmd) {
        if (!cmd || cmd.length === 0)
            return;
        Quickshell.execDetached(cmd);
    }

    function _showHint(msg) {
        hintText = msg;
        hintClearTimer.restart();
    }

    Timer {
        id: hintClearTimer
        interval: 2000
        repeat: false
        onTriggered: root.hintText = ""
    }

    Text {
        visible: root.hintText.length > 0
        Layout.alignment: Qt.AlignRight
        text: root.hintText
        textFormat: Text.PlainText
        color: Theme.yellow
        font {
            family: Theme.fontFamily
            pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
            bold: true
        }
    }

    Row {
        Layout.alignment: Qt.AlignRight
        spacing: Math.round(8 * root.uiScale)

        // Suspend — hold-to-confirm so accidental clicks cannot suspend
        Rectangle {
            id: suspendBtn
            property real holdProgress: 0
            property bool holding: false

            width: suspendRow.implicitWidth + Math.round(24 * root.uiScale)
            height: Math.round(38 * root.uiScale)
            radius: Math.round(Theme.radius * root.uiScale)
            clip: true
            color: (suspendHover.hovered || holding)
                ? Qt.rgba(Theme.blue.r, Theme.blue.g, Theme.blue.b, 0.22)
                : Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.80)
            border.width: 1
            border.color: (suspendHover.hovered || holding) ? Theme.blue : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.55)

            Rectangle {
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                width: Math.round(parent.width * suspendBtn.holdProgress)
                color: Qt.rgba(Theme.blue.r, Theme.blue.g, Theme.blue.b, 0.38)
            }

            Row {
                id: suspendRow
                anchors.centerIn: parent
                spacing: Math.round(7 * root.uiScale)

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰤄"
                    color: Theme.blue
                    font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale) }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Suspend"
                    color: Theme.fg
                    font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * root.uiScale); bold: true }
                }
            }

            NumberAnimation {
                id: suspendHoldAnim
                target: suspendBtn
                property: "holdProgress"
                from: 0
                to: 1
                duration: Math.max(400, Config.launcher.confirmDelayMs)
                onFinished: {
                    if (suspendBtn.holding) {
                        suspendBtn.holding = false;
                        suspendBtn.holdProgress = 0;
                        root._runCommand(root._toCmd(Config.launcher.suspendCommand));
                    }
                }
            }

            HoverHandler { id: suspendHover; cursorShape: Qt.PointingHandCursor }
            MouseArea {
                anchors.fill: parent
                onPressed: {
                    suspendBtn.holding = true;
                    suspendBtn.holdProgress = 0;
                    root._showHint("Hold to Suspend…");
                    suspendHoldAnim.restart();
                }
                onReleased: {
                    if (suspendBtn.holding) {
                        suspendBtn.holding = false;
                        suspendHoldAnim.stop();
                        suspendBtn.holdProgress = 0;
                        root._showHint("Hold to confirm Suspend");
                    }
                }
                onCanceled: {
                    suspendBtn.holding = false;
                    suspendHoldAnim.stop();
                    suspendBtn.holdProgress = 0;
                }
            }
        }

        // Reboot — hold-to-confirm
        Rectangle {
            id: rebootBtn
            property real holdProgress: 0
            property bool holding: false

            width: rebootRow.implicitWidth + Math.round(24 * root.uiScale)
            height: Math.round(38 * root.uiScale)
            radius: Math.round(Theme.radius * root.uiScale)
            clip: true
            color: (rebootHover.hovered || holding)
                ? Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.18)
                : Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.80)
            border.width: 1
            border.color: (rebootHover.hovered || holding) ? Theme.yellow : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.55)

            Rectangle {
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                width: Math.round(parent.width * rebootBtn.holdProgress)
                color: Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.38)
            }

            Row {
                id: rebootRow
                anchors.centerIn: parent
                spacing: Math.round(7 * root.uiScale)

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰜉"
                    color: Theme.yellow
                    font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale) }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Reboot"
                    color: Theme.fg
                    font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * root.uiScale); bold: true }
                }
            }

            NumberAnimation {
                id: rebootHoldAnim
                target: rebootBtn
                property: "holdProgress"
                from: 0
                to: 1
                duration: Math.max(400, Config.launcher.confirmDelayMs)
                onFinished: {
                    if (rebootBtn.holding) {
                        rebootBtn.holding = false;
                        rebootBtn.holdProgress = 0;
                        root._runCommand(["systemctl", "reboot"]);
                    }
                }
            }

            HoverHandler { id: rebootHover; cursorShape: Qt.PointingHandCursor }
            MouseArea {
                anchors.fill: parent
                onPressed: {
                    rebootBtn.holding = true;
                    rebootBtn.holdProgress = 0;
                    root._showHint("Hold to Reboot…");
                    rebootHoldAnim.restart();
                }
                onReleased: {
                    if (rebootBtn.holding) {
                        rebootBtn.holding = false;
                        rebootHoldAnim.stop();
                        rebootBtn.holdProgress = 0;
                        root._showHint("Hold to confirm Reboot");
                    }
                }
                onCanceled: {
                    rebootBtn.holding = false;
                    rebootHoldAnim.stop();
                    rebootBtn.holdProgress = 0;
                }
            }
        }

        // Shutdown — hold-to-confirm
        Rectangle {
            id: shutdownBtn
            property real holdProgress: 0
            property bool holding: false

            width: shutdownRow.implicitWidth + Math.round(24 * root.uiScale)
            height: Math.round(38 * root.uiScale)
            radius: Math.round(Theme.radius * root.uiScale)
            clip: true
            color: (shutdownHover.hovered || holding)
                ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.18)
                : Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.80)
            border.width: 1
            border.color: (shutdownHover.hovered || holding) ? Theme.red : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.55)

            Rectangle {
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                width: Math.round(parent.width * shutdownBtn.holdProgress)
                color: Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.38)
            }

            Row {
                id: shutdownRow
                anchors.centerIn: parent
                spacing: Math.round(7 * root.uiScale)

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰐥"
                    color: Theme.red
                    font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale) }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Shutdown"
                    color: Theme.fg
                    font { family: Theme.fontFamily; pixelSize: Math.round(Theme.fontSize * root.uiScale); bold: true }
                }
            }

            NumberAnimation {
                id: shutdownHoldAnim
                target: shutdownBtn
                property: "holdProgress"
                from: 0
                to: 1
                duration: Math.max(400, Config.launcher.confirmDelayMs)
                onFinished: {
                    if (shutdownBtn.holding) {
                        shutdownBtn.holding = false;
                        shutdownBtn.holdProgress = 0;
                        root._runCommand(["systemctl", "poweroff"]);
                    }
                }
            }

            HoverHandler { id: shutdownHover; cursorShape: Qt.PointingHandCursor }
            MouseArea {
                anchors.fill: parent
                onPressed: {
                    shutdownBtn.holding = true;
                    shutdownBtn.holdProgress = 0;
                    root._showHint("Hold to Shutdown…");
                    shutdownHoldAnim.restart();
                }
                onReleased: {
                    if (shutdownBtn.holding) {
                        shutdownBtn.holding = false;
                        shutdownHoldAnim.stop();
                        shutdownBtn.holdProgress = 0;
                        root._showHint("Hold to confirm Shutdown");
                    }
                }
                onCanceled: {
                    shutdownBtn.holding = false;
                    shutdownHoldAnim.stop();
                    shutdownBtn.holdProgress = 0;
                }
            }
        }
    }
}
