import QtQuick
import QtQuick.Layouts
import qs.config

Rectangle {
    id: root

    property var targetNetwork: null
    property real uiScale: 1.0
    property bool showPassword: false

    signal submitted(var network, string passphrase)
    signal cancelled()

    function focusInput() {
        passwordInput.text = "";
        showPassword = false;
        passwordInput.forceActiveFocus();
        Qt.callLater(() => {
            if (root.targetNetwork !== null)
                passwordInput.forceActiveFocus();
        });
    }

    function clearInput() {
        passwordInput.text = "";
        showPassword = false;
    }

    visible: targetNetwork !== null
    Layout.fillWidth: true
    implicitHeight: passCol.implicitHeight + Math.round(16 * uiScale)
    radius: Math.round(Theme.radius * uiScale)
    color: Theme.surface
    border.width: 1
    border.color: Theme.blue

    function _submit() {
        if (!targetNetwork || passwordInput.text.length === 0)
            return;
        const net = targetNetwork;
        const psk = passwordInput.text;
        clearInput();
        submitted(net, psk);
    }

    ColumnLayout {
        id: passCol
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: Math.round(8 * root.uiScale)
        }
        spacing: Math.round(8 * root.uiScale)

        Text {
            Layout.fillWidth: true
            text: root.targetNetwork ? ("Password for \"" + root.targetNetwork.name + "\"") : ""
            textFormat: Text.PlainText
            color: Theme.blue
            elide: Text.ElideRight
            font {
                family: Theme.fontFamily
                pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                bold: true
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(6 * root.uiScale)

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.round(34 * root.uiScale)
                radius: Math.round((Theme.radius - 2) * root.uiScale)
                color: Theme.bg
                border.width: 1
                border.color: passwordInput.activeFocus ? Theme.accent : Theme.muted

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: Math.round(10 * root.uiScale)
                        rightMargin: Math.round(8 * root.uiScale)
                    }
                    spacing: Math.round(6 * root.uiScale)

                    TextInput {
                        id: passwordInput
                        Layout.fillWidth: true
                        color: Theme.fg
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.bg
                        echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                        clip: true
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        }

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            visible: passwordInput.text.length === 0
                            text: "Enter Wi-Fi passphrase…"
                            color: Theme.muted
                            font: passwordInput.font
                        }

                        Keys.onReturnPressed: root._submit()
                        Keys.onEnterPressed: root._submit()
                        Keys.onEscapePressed: {
                            root.clearInput();
                            root.cancelled();
                        }
                    }

                    Text {
                        text: root.showPassword ? "󰈉" : "󰈈"
                        color: showPassHover.hovered ? Theme.fg : Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        }
                        HoverHandler { id: showPassHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            acceptedButtons: Qt.LeftButton
                            onTapped: root.showPassword = !root.showPassword
                        }
                    }
                }
            }

            Rectangle {
                implicitHeight: Math.round(34 * root.uiScale)
                implicitWidth: connectBtnLbl.implicitWidth + Math.round(18 * root.uiScale)
                radius: Math.round((Theme.radius - 2) * root.uiScale)
                color: passwordInput.text.length > 0 ? Theme.accent : Theme.muted

                Text {
                    id: connectBtnLbl
                    anchors.centerIn: parent
                    text: "Connect"
                    color: Theme.bg
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                        bold: true
                    }
                }

                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: root._submit()
                }
            }

            Rectangle {
                implicitHeight: Math.round(34 * root.uiScale)
                implicitWidth: cancelBtnLbl.implicitWidth + Math.round(16 * root.uiScale)
                radius: Math.round((Theme.radius - 2) * root.uiScale)
                color: cancelHover.hovered ? Theme.muted : Theme.bg

                Text {
                    id: cancelBtnLbl
                    anchors.centerIn: parent
                    text: "Cancel"
                    color: Theme.fg
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                    }
                }

                HoverHandler { id: cancelHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: {
                        root.clearInput();
                        root.cancelled();
                    }
                }
            }
        }
    }
}
