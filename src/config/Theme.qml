pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    // Colors
    readonly property color bg: Config.theme.bg
    readonly property color surface: Config.theme.surface
    readonly property color fg: Config.theme.fg
    readonly property color muted: Config.theme.muted
    readonly property color accent: Config.theme.accent
    readonly property color blue: Config.theme.blue
    readonly property color yellow: Config.theme.yellow
    readonly property color red: Config.theme.red
    readonly property color green: Config.theme.green

    // Typography
    readonly property string fontFamily: Config.theme.fontFamily
    readonly property int fontSize: Config.theme.fontSize
    readonly property int fontSizeSmall: Math.max(10, Config.theme.fontSize - 3)

    // Geometry
    readonly property int barHeight: Config.bar.height
    readonly property int barMargin: Config.bar.margin
    readonly property int pillHeight: Config.bar.pillHeight
    readonly property int pillPadding: Config.bar.pillPadding
    readonly property int radius: Config.theme.radius
    readonly property int spacing: Config.bar.spacing

    // Animations
    readonly property int animFast: Config.theme.animSpeed
    readonly property int animNormal: Math.round(Config.theme.animSpeed * 1.4)
    readonly property int animEasing: Easing.OutCubic
}
