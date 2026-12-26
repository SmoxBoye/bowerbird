import QtQuick
import qs.config
import qs.components

MediaCard {
    visible: Config.lock.showMedia && hasMedia
    allowRemoteArt: false
    radius: Math.round((Theme.radius + 4) * uiScale)
    cardColor: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.80)
    cardBorderColor: Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.55)
}
