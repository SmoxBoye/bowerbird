import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import qs.config
import qs.services

Rectangle {
    id: card

    required property var entry
    property real uiScale: 1.0
    property bool isPopup: false
    property bool selected: false

    signal cardClicked()
    signal cardDismissed()

    readonly property bool isCritical: !!entry && entry.urgency === "critical"
    readonly property bool isLow: !!entry && entry.urgency === "low"
    readonly property bool canReveal: Notifications.canRevealEntry(entry, !isPopup)
    readonly property bool baseBlurred: Notifications.shouldBlurEntry(entry, !isPopup)
    readonly property bool hoverPeeking: baseBlurred && Config.notifications.blurHoverReveal && cardHover.hovered
    readonly property bool isBlurred: baseBlurred && !hoverPeeking

    property real effectiveBlur: isBlurred ? 1.0 : 0.0
    property bool replyOpen: false

    Behavior on effectiveBlur {
        NumberAnimation {
            duration: Theme.animNormal
            easing.type: Theme.animEasing
        }
    }

    readonly property color urgencyAccent: isCritical
        ? Theme.red
        : (isLow ? Theme.muted : Theme.accent)

    readonly property color borderTargetColor: {
        if (isCritical)
            return Theme.red;
        if (selected)
            return Theme.accent;
        if (isBlurred)
            return Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.55);
        return isPopup ? Theme.muted : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.5);
    }

    readonly property real progressRatio: (isPopup && entry && entry.popupTimeoutMs > 0)
        ? Math.max(0, Math.min(1, entry.popupRemainingMs / entry.popupTimeoutMs))
        : 0

    implicitHeight: mainCol.implicitHeight + Math.round((isPopup ? 24 : 22) * uiScale)
    radius: Math.round((Theme.radius + 4) * uiScale)
    color: selected
        ? Theme.surface
        : (isPopup ? Theme.bg : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.65))
    border.width: (isCritical || selected) ? Math.max(1, Math.round(1.5 * uiScale)) : 1
    border.color: borderTargetColor
    clip: true

    Behavior on color {
        ColorAnimation { duration: Theme.animFast }
    }

    Behavior on border.color {
        ColorAnimation { duration: Theme.animFast }
    }

    onIsBlurredChanged: {
        if (isBlurred && replyOpen) {
            replyOpen = false;
            ShellState.notificationReplyFocused = false;
        }
    }

    Component.onDestruction: {
        if (replyOpen)
            ShellState.notificationReplyFocused = false;
    }

    HoverHandler {
        id: cardHover
        onHoveredChanged: {
            if (card.isPopup && card.entry)
                Notifications.setPopupHovered(card.entry, hovered);
        }
    }

    // Left accent bar (critical notifications or keyboard-selected item in center)
    Rectangle {
        visible: card.isCritical || card.selected
        anchors {
            left: parent.left
            top: parent.top
            bottom: parent.bottom
            margins: Math.round(6 * card.uiScale)
        }
        width: Math.round(3 * card.uiScale)
        radius: Math.round(2 * card.uiScale)
        color: card.urgencyAccent
    }

    // Background click handler (left = select / invoke default, right or middle = dismiss)
    TapHandler {
        acceptedButtons: Qt.LeftButton
        onTapped: {
            if (card.isPopup) {
                if (card.isBlurred)
                    Notifications.hidePopup(card.entry);
                else
                    Notifications.invokeDefault(card.entry);
            } else {
                card.cardClicked();
            }
        }
    }

    TapHandler {
        acceptedButtons: Qt.RightButton | Qt.MiddleButton
        onTapped: {
            card.cardDismissed();
            Notifications.dismissEntry(card.entry);
        }
    }

    ColumnLayout {
        id: mainCol
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            leftMargin: Math.round((card.isCritical || card.selected ? 18 : 14) * card.uiScale)
            rightMargin: Math.round(14 * card.uiScale)
            topMargin: Math.round(12 * card.uiScale)
        }
        spacing: Math.round(9 * card.uiScale)

        // --- Header row: app icon + app name + timestamp + peek + dismiss ---
        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(8 * card.uiScale)

            // App icon or fallback glyph
            Item {
                implicitWidth: Math.round(20 * card.uiScale)
                implicitHeight: Math.round(20 * card.uiScale)

                Image {
                    id: appIconImg
                    readonly property int iconPx: Math.round(18 * card.uiScale)
                    visible: !!card.entry && card.entry.appIcon !== "" && status !== Image.Error
                        && (!card.isBlurred || Config.notifications.blurShowAppName)
                    anchors.centerIn: parent
                    source: (card.entry && (!card.isBlurred || Config.notifications.blurShowAppName)) ? card.entry.appIcon : ""
                    width: iconPx
                    height: iconPx
                    sourceSize.width: iconPx * 2
                    sourceSize.height: iconPx * 2
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }

                Text {
                    visible: !appIconImg.visible
                    anchors.centerIn: parent
                    text: card.isBlurred && !Config.notifications.blurShowAppName
                        ? "󰗹"
                        : (card.isCritical ? "󰀪" : "󰂚")
                    color: card.isBlurred ? Theme.red : card.urgencyAccent
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 2) * card.uiScale)
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: {
                    if (!card.entry)
                        return "";
                    if (card.isBlurred && !Config.notifications.blurShowAppName)
                        return "Hidden Notification";
                    return card.entry.appName;
                }
                color: card.isCritical ? Theme.red : Theme.blue
                elide: Text.ElideRight
                textFormat: Text.PlainText
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSize * card.uiScale)
                    bold: true
                }
            }

            // Critical badge
            Rectangle {
                visible: card.isCritical
                implicitHeight: Math.round(20 * card.uiScale)
                implicitWidth: critLbl.implicitWidth + Math.round(12 * card.uiScale)
                radius: Math.round(4 * card.uiScale)
                color: Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.18)
                border.width: 1
                border.color: Theme.red

                Text {
                    id: critLbl
                    anchors.centerIn: parent
                    text: "CRITICAL"
                    color: Theme.red
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * card.uiScale)
                        bold: true
                    }
                }
            }

            // Relative timestamp
            Text {
                text: card.entry ? Notifications.formatRelativeTime(card.entry.timestamp, Notifications.timeRev) : ""
                color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.58)
                textFormat: Text.PlainText
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round((Theme.fontSizeSmall + 1) * card.uiScale)
                }
            }

            // Per-notification peek / re-hide button when privacy blur is active
            Rectangle {
                visible: card.canReveal
                implicitWidth: Math.round(26 * card.uiScale)
                implicitHeight: Math.round(26 * card.uiScale)
                radius: Math.round(6 * card.uiScale)
                color: peekHover.hovered
                    ? Theme.muted
                    : (card.isBlurred ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.16) : Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.16))

                Text {
                    anchors.centerIn: parent
                    text: card.isBlurred ? "󰈈" : "󰈉"
                    color: card.isBlurred ? Theme.red : Theme.green
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSize * card.uiScale)
                    }
                }

                HoverHandler {
                    id: peekHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    gesturePolicy: TapHandler.ReleaseWithinBounds
                    onTapped: Notifications.toggleReveal(card.entry)
                }
            }

            // Dismiss button
            Rectangle {
                implicitWidth: Math.round(26 * card.uiScale)
                implicitHeight: Math.round(26 * card.uiScale)
                radius: Math.round(6 * card.uiScale)
                color: closeHover.hovered ? Theme.muted : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "󰅖"
                    color: closeHover.hovered ? Theme.fg : Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.6)
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSize * card.uiScale)
                    }
                }

                HoverHandler {
                    id: closeHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    gesturePolicy: TapHandler.ReleaseWithinBounds
                    onTapped: {
                        card.cardDismissed();
                        Notifications.dismissEntry(card.entry);
                    }
                }
            }
        }

        // --- Body area (GPU-blurred when streaming privacy blur is active) ---
        Item {
            id: bodyContainer
            Layout.fillWidth: true
            implicitHeight: Math.max(
                contentCol.implicitHeight,
                card.isBlurred ? Math.round(52 * card.uiScale) : 0
            )
            clip: true

            ColumnLayout {
                id: contentCol
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                }
                spacing: Math.round(8 * card.uiScale)
                enabled: !card.isBlurred

                // Apply real Gaussian blur via QtQuick.Effects.MultiEffect when blurred
                layer.enabled: card.effectiveBlur > 0.01
                layer.smooth: true
                layer.effect: MultiEffect {
                    blurEnabled: true
                    blurMax: 64
                    blur: card.effectiveBlur
                    blurMultiplier: 1.0
                    saturation: -0.45 * card.effectiveBlur
                    brightness: -0.18 * card.effectiveBlur
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(12 * card.uiScale)

                    // Optional notification image / avatar
                    Rectangle {
                        id: thumbFrame
                        readonly property int thumbPx: Math.round(52 * card.uiScale)
                        visible: !!card.entry && card.entry.image !== "" && thumbImg.status !== Image.Error
                        Layout.alignment: Qt.AlignTop
                        implicitWidth: thumbPx
                        implicitHeight: thumbPx
                        radius: Math.round(Theme.radius * card.uiScale)
                        color: Theme.bg
                        clip: true

                        Image {
                            id: thumbImg
                            anchors.fill: parent
                            source: (card.entry && !card.isBlurred) ? card.entry.image : ""
                            sourceSize.width: thumbFrame.thumbPx * 2
                            sourceSize.height: thumbFrame.thumbPx * 2
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(4 * card.uiScale)

                        Text {
                            visible: !!card.entry && card.entry.summary !== ""
                            Layout.fillWidth: true
                            text: card.entry ? card.entry.summary : ""
                            color: Qt.lighter(Theme.fg, 1.15)
                            wrapMode: Text.Wrap
                            maximumLineCount: card.isPopup ? 2 : 3
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round((Theme.fontSize + 3) * card.uiScale)
                                bold: true
                            }
                        }

                        Text {
                            visible: !!card.entry && card.entry.body !== ""
                            Layout.fillWidth: true
                            text: card.entry ? card.entry.body : ""
                            color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.94)
                            wrapMode: Text.Wrap
                            lineHeight: 1.18
                            maximumLineCount: card.isPopup ? 4 : 8
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round((Theme.fontSize + 1) * card.uiScale)
                            }
                        }
                    }
                }

                // Action buttons + Inline Reply trigger
                Flow {
                    visible: !!card.entry && (card.entry.actions.length > 0 || (card.entry.hasInlineReply && !card.isPopup))
                    Layout.fillWidth: true
                    spacing: Math.round(8 * card.uiScale)

                    Repeater {
                        model: card.entry ? card.entry.actions : []

                        Rectangle {
                            id: actionBtn
                            required property var modelData

                            implicitHeight: Math.round(30 * card.uiScale)
                            implicitWidth: Math.min(
                                contentCol.width,
                                actLabel.implicitWidth + Math.round(20 * card.uiScale)
                            )
                            radius: Math.round(6 * card.uiScale)
                            color: actHover.hovered ? Theme.muted : Theme.bg
                            border.width: 1
                            border.color: actHover.hovered ? Theme.accent : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.55)

                            Text {
                                id: actLabel
                                anchors.centerIn: parent
                                width: Math.min(implicitWidth, parent.width - Math.round(16 * card.uiScale))
                                horizontalAlignment: Text.AlignHCenter
                                text: actionBtn.modelData.text
                                color: Theme.fg
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSize * card.uiScale)
                                    bold: true
                                }
                            }

                            HoverHandler {
                                id: actHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            TapHandler {
                                acceptedButtons: Qt.LeftButton
                                gesturePolicy: TapHandler.ReleaseWithinBounds
                                onTapped: Notifications.invokeAction(card.entry, actionBtn.modelData.action)
                            }
                        }
                    }

                    // Reply toggle button (Notification Center only so popups never steal focus)
                    Rectangle {
                        visible: !!card.entry && card.entry.hasInlineReply && !card.isPopup
                        implicitHeight: Math.round(30 * card.uiScale)
                        implicitWidth: replyToggleLbl.implicitWidth + Math.round(20 * card.uiScale)
                        radius: Math.round(6 * card.uiScale)
                        color: card.replyOpen
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2)
                            : (replyBtnHover.hovered ? Theme.muted : Theme.bg)
                        border.width: 1
                        border.color: card.replyOpen ? Theme.accent : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.55)

                        Text {
                            id: replyToggleLbl
                            anchors.centerIn: parent
                            text: "󰑚 Reply"
                            color: card.replyOpen ? Theme.accent : Theme.fg
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSize * card.uiScale)
                                bold: true
                            }
                        }

                        HoverHandler {
                            id: replyBtnHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        TapHandler {
                            acceptedButtons: Qt.LeftButton
                            gesturePolicy: TapHandler.ReleaseWithinBounds
                            onTapped: {
                                card.replyOpen = !card.replyOpen;
                                if (card.replyOpen)
                                    Qt.callLater(() => replyInput.forceActiveFocus());
                            }
                        }
                    }
                }

                // Inline reply composer (only when expanded in Notification Center)
                Rectangle {
                    visible: card.replyOpen && !card.isPopup && !card.isBlurred
                    Layout.fillWidth: true
                    implicitHeight: Math.round(36 * card.uiScale)
                    radius: Math.round(6 * card.uiScale)
                    color: Theme.bg
                    border.width: 1
                    border.color: replyInput.activeFocus ? Theme.accent : Theme.muted

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: Math.round(10 * card.uiScale)
                            rightMargin: Math.round(6 * card.uiScale)
                        }
                        spacing: Math.round(6 * card.uiScale)

                        TextInput {
                            id: replyInput
                            Layout.fillWidth: true
                            color: Theme.fg
                            selectionColor: Theme.muted
                            selectedTextColor: Theme.fg
                            clip: true
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSize * card.uiScale)
                            }

                            onActiveFocusChanged: ShellState.notificationReplyFocused = activeFocus

                            Keys.onEscapePressed: event => {
                                card.replyOpen = false;
                                ShellState.notificationReplyFocused = false;
                                event.accepted = true;
                            }

                            function _submitReply() {
                                if (Notifications.sendReply(card.entry, replyInput.text)) {
                                    replyInput.text = "";
                                    card.replyOpen = false;
                                    ShellState.notificationReplyFocused = false;
                                }
                            }

                            Keys.onReturnPressed: event => {
                                _submitReply();
                                event.accepted = true;
                            }

                            Keys.onEnterPressed: event => {
                                _submitReply();
                                event.accepted = true;
                            }

                            Text {
                                visible: replyInput.text.length === 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: card.entry ? card.entry.inlineReplyPlaceholder : "Reply..."
                                textFormat: Text.PlainText
                                color: Theme.muted
                                font: replyInput.font
                            }
                        }

                        Rectangle {
                            implicitWidth: Math.round(28 * card.uiScale)
                            implicitHeight: Math.round(26 * card.uiScale)
                            radius: Math.round(5 * card.uiScale)
                            color: sendHover.hovered ? Theme.accent : Theme.surface

                            Text {
                                anchors.centerIn: parent
                                text: "󰒊"
                                color: sendHover.hovered ? Theme.bg : Theme.accent
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSize * card.uiScale)
                                }
                            }

                            HoverHandler {
                                id: sendHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            TapHandler {
                                acceptedButtons: Qt.LeftButton
                                gesturePolicy: TapHandler.ReleaseWithinBounds
                                onTapped: replyInput._submitReply()
                            }
                        }
                    }
                }
            }

            // Frosted shield overlay when streaming / privacy blur is engaged
            Item {
                anchors.fill: parent
                visible: card.effectiveBlur > 0.05
                opacity: card.effectiveBlur

                // Subtle tinted scrim so even high-contrast shapes remain completely unreadable on stream
                Rectangle {
                    anchors.fill: parent
                    radius: Math.round(Theme.radius * card.uiScale)
                    color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.52)
                }

                // Centered privacy badge
                Rectangle {
                    anchors.centerIn: parent
                    implicitHeight: Math.round(30 * card.uiScale)
                    implicitWidth: Math.min(parent.width - Math.round(12 * card.uiScale), blurBadgeRow.implicitWidth + Math.round(20 * card.uiScale))
                    radius: Math.round(7 * card.uiScale)
                    color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.88)
                    border.width: 1
                    border.color: Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.65)

                    RowLayout {
                        id: blurBadgeRow
                        anchors.centerIn: parent
                        spacing: Math.round(7 * card.uiScale)

                        Text {
                            text: Notifications.streamDetected ? "󰍹" : "󰗹"
                            color: Theme.red
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSize * card.uiScale)
                            }
                        }

                        Text {
                            text: Notifications.streamDetected ? "Hidden while streaming" : "Hidden (Privacy Blur)"
                            color: Theme.fg
                            elide: Text.ElideRight
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSize * card.uiScale)
                                bold: true
                            }
                        }
                    }
                }
            }
        }
    }

    // Countdown progress bar on auto-expiring popups (pauses on hover)
    Rectangle {
        visible: card.isPopup && !!card.entry && card.entry.popupTimeoutMs > 0
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: Math.round(card.radius * 0.65)
            rightMargin: Math.round(card.radius * 0.65)
            bottomMargin: Math.round(3 * card.uiScale)
        }
        height: Math.max(3, Math.round(3 * card.uiScale))
        radius: height / 2
        color: Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.25)

        Rectangle {
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
            }
            width: Math.round(parent.width * card.progressRatio)
            radius: parent.radius
            color: (card.entry && card.entry.popupHovered) ? Theme.yellow : card.urgencyAccent

            Behavior on width {
                NumberAnimation { duration: 95; easing.type: Easing.Linear }
            }
            Behavior on color {
                ColorAnimation { duration: Theme.animFast }
            }
        }
    }
}
