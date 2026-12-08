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

    function scaleForScreen(screen, monitorName) {
        const overrides = Config.bar.monitorScales;
        if (overrides && monitorName && typeof overrides[monitorName] === "number" && overrides[monitorName] > 0)
            return overrides[monitorName];

        if (!Config.bar.autoScale || !screen)
            return 1.0;

        const dpr = screen.devicePixelRatio > 0 ? screen.devicePixelRatio : 1.0;
        let effectiveDpi = Config.bar.referenceDpi;
        if (screen.physicalPixelDensity > 0)
            effectiveDpi = (screen.physicalPixelDensity * 25.4) / dpr;
        else if (screen.logicalPixelDensity > 0)
            effectiveDpi = screen.logicalPixelDensity * 25.4;

        const refDpi = Config.bar.referenceDpi > 0 ? Config.bar.referenceDpi : 120;
        const raw = effectiveDpi / refDpi;
        const clamped = Math.max(Config.bar.minScale, Math.min(Config.bar.maxScale, raw));
        return Math.round(clamped * 20) / 20;
    }
}
