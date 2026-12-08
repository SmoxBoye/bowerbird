pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string configPath: {
        const override = Quickshell.env("BOWERBIRD_CONFIG");
        if (override && override.length > 0)
            return override;
        const xdg = Quickshell.env("XDG_CONFIG_HOME");
        if (xdg && xdg.length > 0)
            return xdg + "/bowerbird/config.json";
        const home = Quickshell.env("HOME");
        return (home && home.length > 0 ? home : "/tmp") + "/.config/bowerbird/config.json";
    }

    readonly property alias theme: adapter.theme
    readonly property alias bar: adapter.bar
    readonly property alias stats: adapter.stats
    readonly property alias workspaces: adapter.workspaces
    readonly property alias modules: adapter.modules

    function reload() {
        fileView.reload();
    }

    FileView {
        id: fileView
        path: root.configPath
        blockLoading: true
        printErrors: false
        watchChanges: true

        onFileChanged: reload()

        JsonAdapter {
            id: adapter

            property JsonObject theme: JsonObject {
                property string bg: "#1a1b26"
                property string surface: "#24283b"
                property string fg: "#a9b1d6"
                property string muted: "#444b6a"
                property string accent: "#0db9d7"
                property string blue: "#bcd0fb"
                property string yellow: "#e0af68"
                property string red: "#f7768e"
                property string green: "#9ece6a"
                property string fontFamily: "JetBrainsMono Nerd Font"
                property int fontSize: 14
                property int radius: 8
                property int animSpeed: 140
            }

            property JsonObject bar: JsonObject {
                property int height: 35
                property int margin: 4
                property int pillHeight: 26
                property int pillPadding: 12
                property int spacing: 8
                property string clockFormat: "ddd dd MMM  HH:mm"
                property bool showClockSeconds: false
                property bool showWeekNumber: true
                property string weekPrefix: "v."
                property bool showSystemTray: true
                property int trayIconSize: 16
                property string menuIcon: "󱄅"
            }

            property JsonObject stats: JsonObject {
                property int pollIntervalMs: 2000
                property real cpuSmoothing: 0.3
                property bool showCpu: true
                property bool showMem: true
                property bool showCpuTemp: true
                property int cpuThreshold: 50
                property int memThreshold: 50
                property int tempThreshold: 60
                property string cpuTempPath: ""
                property bool showMouseBattery: true
                property string mouseModelFilter: ""
                property bool showHeadsetBattery: true
                property int headsetPollIntervalMs: 30000
            }

            property JsonObject workspaces: JsonObject {
                property int activeMinWidth: 40
                property int neighborMinWidth: 30
                property int needleWidth: 4
                property int iconSize: 16
            }

            property JsonObject modules: JsonObject {
                property bool bar: true
                property bool launcher: false
                property bool notifications: false
                property bool osd: false
            }
        }
    }
}
