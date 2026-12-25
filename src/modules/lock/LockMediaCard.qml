import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import qs.config

Rectangle {
    id: root

    property real uiScale: 1.0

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

    visible: Config.lock.showMedia && hasMedia
    implicitWidth: Math.round(350 * uiScale)
    implicitHeight: contentCol.implicitHeight + Math.round(20 * uiScale)
    radius: Math.round((Theme.radius + 4) * uiScale)
    color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.80)
    border.width: 1
    border.color: Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.55)

    // Keep track position ticking gently while playing on the lock screen
    Timer {
        interval: 1000
        running: root.visible && root.activePlayer !== null && root.activePlayer.isPlaying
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

            // Album art thumbnail
            Rectangle {
                implicitWidth: Math.round(46 * root.uiScale)
                implicitHeight: Math.round(46 * root.uiScale)
                radius: Math.round(Theme.radius * root.uiScale)
                color: Theme.surface
                clip: true

                Image {
                    id: artImg
                    anchors.fill: parent
                    visible: status === Image.Ready
                    source: root.activePlayer ? (root.activePlayer.trackArtUrl || "") : ""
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

            // Track title & artist
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Math.round(2 * root.uiScale)

                Text {
                    Layout.fillWidth: true
                    text: (root.activePlayer && root.activePlayer.trackTitle) || "Playing"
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
                    color: Theme.muted
                    elide: Text.ElideRight
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                    }
                }
            }

            // Transport controls: Previous / Play-Pause / Next
            Row {
                spacing: Math.round(4 * root.uiScale)

                Rectangle {
                    visible: root.activePlayer !== null && root.activePlayer.canGoPrevious
                    width: Math.round(30 * root.uiScale)
                    height: Math.round(30 * root.uiScale)
                    radius: Math.round(6 * root.uiScale)
                    color: prevHover.hovered ? Theme.surface : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "󰒮"
                        color: prevHover.hovered ? Theme.fg : Theme.muted
                        font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale) }
                    }

                    HoverHandler { id: prevHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        acceptedButtons: Qt.LeftButton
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
                        onTapped: if (root.activePlayer) root.activePlayer.togglePlaying()
                    }
                }

                Rectangle {
                    visible: root.activePlayer !== null && root.activePlayer.canGoNext
                    width: Math.round(30 * root.uiScale)
                    height: Math.round(30 * root.uiScale)
                    radius: Math.round(6 * root.uiScale)
                    color: nextHover.hovered ? Theme.surface : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "󰒭"
                        color: nextHover.hovered ? Theme.fg : Theme.muted
                        font { family: Theme.fontFamily; pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale) }
                    }

                    HoverHandler { id: nextHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: if (root.activePlayer) root.activePlayer.next()
                    }
                }
            }
        }

        // Subtle playback progress bar
        Rectangle {
            visible: root.activePlayer !== null && root.activePlayer.lengthSupported && root.activePlayer.length > 0
            Layout.fillWidth: true
            implicitHeight: Math.max(3, Math.round(3 * root.uiScale))
            radius: implicitHeight / 2
            color: Theme.surface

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
