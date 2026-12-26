import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import qs.config

Rectangle {
    id: root

    property real uiScale: 1.0
    property color cardColor: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.65)
    property color cardBorderColor: Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.45)
    property bool allowRemoteArt: true
    property bool timerActive: true

    readonly property var activePlayer: {
        const list = Mpris.players ? Mpris.players.values : [];
        let pausedFallback = null;
        for (let i = 0; i < list.length; i++) {
            const p = list[i];
            if (!p)
                continue;
            const hasTitle = p.trackTitle && p.trackTitle.length > 0;
            if (p.isPlaying)
                return p;
            if (!pausedFallback && hasTitle && p.playbackState === MprisPlaybackState.Paused)
                pausedFallback = p;
        }
        return pausedFallback;
    }

    readonly property bool hasMedia: activePlayer !== null
    readonly property real progressRatio: {
        if (!activePlayer || !activePlayer.lengthSupported || activePlayer.length <= 0)
            return 0;
        return Math.max(0, Math.min(1, activePlayer.position / activePlayer.length));
    }

    visible: hasMedia
    implicitWidth: Math.round(350 * uiScale)
    implicitHeight: contentCol.implicitHeight + Math.round(20 * uiScale)
    radius: Math.round((Theme.radius + 2) * uiScale)
    color: cardColor
    border.width: 1
    border.color: cardBorderColor

    // Absorb clicks on the card so lockscreen clicks never fall through to background grace unlock
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: mouse => { mouse.accepted = true; }
    }

    Timer {
        interval: 1000
        running: root.visible && root.timerActive && root.activePlayer !== null && root.activePlayer.isPlaying
        repeat: true
        onTriggered: {
            if (root.activePlayer)
                root.activePlayer.positionChanged();
        }
    }

    ColumnLayout {
        id: contentCol
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: Math.round(10 * root.uiScale)
        }
        spacing: Math.round(8 * root.uiScale)

        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(12 * root.uiScale)

            Rectangle {
                implicitWidth: Math.round(44 * root.uiScale)
                implicitHeight: Math.round(44 * root.uiScale)
                radius: Math.round(Theme.radius * root.uiScale)
                color: Theme.bg
                clip: true

                Image {
                    id: artImg
                    anchors.fill: parent
                    visible: status === Image.Ready
                    source: {
                        const raw = root.activePlayer ? String(root.activePlayer.trackArtUrl || "").trim() : "";
                        if (!raw)
                            return "";
                        if (raw.startsWith("file://") || raw.startsWith("image://") || raw.startsWith("qrc://"))
                            return raw;
                        if (raw.startsWith("/"))
                            return "file://" + raw;
                        if (root.allowRemoteArt && (raw.startsWith("https://") || raw.startsWith("http://")))
                            return raw;
                        return "";
                    }
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }

                Text {
                    anchors.centerIn: parent
                    visible: !artImg.visible
                    text: "󰎆"
                    color: Theme.accent
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 6) * root.uiScale)
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Math.round(2 * root.uiScale)

                Text {
                    Layout.fillWidth: true
                    text: (root.activePlayer && root.activePlayer.trackTitle) || "Playing"
                    textFormat: Text.PlainText
                    color: Theme.fg
                    elide: Text.ElideRight
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        bold: true
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: {
                        if (!root.activePlayer)
                            return "";
                        if (root.activePlayer.trackArtist && root.activePlayer.trackArtist.length > 0)
                            return root.activePlayer.trackArtist;
                        return root.activePlayer.identity || "";
                    }
                    textFormat: Text.PlainText
                    color: Theme.muted
                    elide: Text.ElideRight
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                    }
                }
            }

            Row {
                spacing: Math.round(4 * root.uiScale)

                Rectangle {
                    visible: root.activePlayer !== null && root.activePlayer.canGoPrevious
                    width: Math.round(30 * root.uiScale)
                    height: Math.round(30 * root.uiScale)
                    radius: Math.round(6 * root.uiScale)
                    color: prevHover.hovered ? Theme.bg : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "󰒮"
                        color: prevHover.hovered ? Theme.fg : Theme.muted
                        font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale) }
                    }

                    HoverHandler { id: prevHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        gesturePolicy: TapHandler.ReleaseWithinBounds
                        onTapped: if (root.activePlayer) root.activePlayer.previous()
                    }
                }

                Rectangle {
                    visible: root.activePlayer !== null && (root.activePlayer.canTogglePlaying || root.activePlayer.canPlay || root.activePlayer.canPause)
                    width: Math.round(32 * root.uiScale)
                    height: Math.round(32 * root.uiScale)
                    radius: width / 2
                    color: playHover.hovered
                        ? Theme.accent
                        : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2)

                    Text {
                        anchors.centerIn: parent
                        text: (root.activePlayer && root.activePlayer.isPlaying) ? "󰏤" : "󰐊"
                        color: playHover.hovered ? Theme.bg : Theme.accent
                        font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 3) * root.uiScale) }
                    }

                    HoverHandler { id: playHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        gesturePolicy: TapHandler.ReleaseWithinBounds
                        onTapped: if (root.activePlayer) root.activePlayer.togglePlaying()
                    }
                }

                Rectangle {
                    visible: root.activePlayer !== null && root.activePlayer.canGoNext
                    width: Math.round(30 * root.uiScale)
                    height: Math.round(30 * root.uiScale)
                    radius: Math.round(6 * root.uiScale)
                    color: nextHover.hovered ? Theme.bg : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "󰒭"
                        color: nextHover.hovered ? Theme.fg : Theme.muted
                        font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale) }
                    }

                    HoverHandler { id: nextHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        gesturePolicy: TapHandler.ReleaseWithinBounds
                        onTapped: if (root.activePlayer) root.activePlayer.next()
                    }
                }
            }
        }

        Rectangle {
            visible: root.activePlayer !== null && root.activePlayer.lengthSupported && root.activePlayer.length > 0
            Layout.fillWidth: true
            implicitHeight: Math.max(3, Math.round(3 * root.uiScale))
            radius: implicitHeight / 2
            color: Theme.bg

            Rectangle {
                anchors {
                    left: parent.left
                    top: parent.top
                    bottom: parent.bottom
                }
                width: Math.round(parent.width * root.progressRatio)
                radius: parent.radius
                color: Theme.accent
            }
        }
    }
}
