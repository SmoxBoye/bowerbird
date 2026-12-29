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
        return (home && home.length > 0) ? (home + "/.config/bowerbird/config.json") : "";
    }

    readonly property alias theme: adapter.theme
    readonly property alias bar: adapter.bar
    readonly property alias stats: adapter.stats
    readonly property alias workspaces: adapter.workspaces
    readonly property alias launcher: adapter.launcher
    readonly property alias bedtime: adapter.bedtime
    readonly property alias privacy: adapter.privacy
    readonly property alias streamShield: adapter.streamShield
    readonly property alias audio: adapter.audio
    readonly property alias kiwi: adapter.kiwi
    readonly property alias network: adapter.network
    readonly property alias lock: adapter.lock
    readonly property alias timers: adapter.timers
    readonly property alias notifications: adapter.notifications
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
                property string position: "bottom"
                property list<string> preferredMonitors: ["HDMI-A-1", "DP-3", "DP-2"]
                property int primaryWaitMs: 10000
                property int height: 35
                property int margin: 4
                property int pillHeight: 26
                property int pillPadding: 12
                property int spacing: 8
                property int compactWidth: 1600
                property string clockFormat: "ddd dd MMM  HH:mm"
                property bool showClockSeconds: false
                property bool showWeekNumber: true
                property string weekPrefix: "v."
                property bool showSystemTray: true
                property bool showInputMethod: true
                property bool showKiwi: true
                property bool showNetwork: true
                property int trayIconSize: 16
                property bool autoScale: true
                property real referenceDpi: 120
                property real minScale: 0.8
                property real maxScale: 2.0
                property var monitorScales: ({})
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
                property bool showLaptopBattery: true
                property int headsetPollIntervalMs: 30000
                property bool batteryAlerts: true
                property int batteryLowThreshold: 15
                property int batteryCriticalThreshold: 5
                property int batteryFinalThreshold: 1
                property int batteryEtaWarningMinutes: 20
                property int batteryEtaWindowSeconds: 300
                property int batteryEtaHalfLifeSeconds: 90
                property bool autoPowerSaverOnBattery: false
                property int batteryToastDurationMs: 8500
            }

            property JsonObject workspaces: JsonObject {
                property int activeMinWidth: 40
                property int neighborMinWidth: 30
                property int needleWidth: 4
                property int iconSize: 16
            }

            property JsonObject launcher: JsonObject {
                property int width: 620
                property int maxResults: 8
                property int confirmDelayMs: 900
                property int maxHistoryPerItem: 50
                property int maxTrackedItems: 200
                property real frecencyHalfLifeDays: 1.0
                property list<string> lockCommand: ["hyprlock"]
                property list<string> suspendCommand: ["systemctl", "suspend"]
                property list<string> rebootCommand: ["hyprshutdown", "-t", "Restarting...", "--post-cmd", "systemctl reboot"]
                property list<string> rebootWindowsCommand: ["hyprshutdown", "-t", "Rebooting into Windows...", "--post-cmd", "reboot-windows"]
                property list<string> shutdownCommand: ["hyprshutdown", "-t", "Shutting down...", "--post-cmd", "systemctl poweroff"]
                property var providers: [
                    {
                        id: "nix",
                        prefix: "nix ",
                        badge: "NIXPKGS",
                        glyph: "󱄅",
                        accent: "blue",
                        type: "template",
                        minQueryLength: 1,
                        placeholder: "Type a package name to search Nixpkgs...",
                        title: "Search Nixpkgs for \"{query}\"",
                        subtitle: "Open search.nixos.org (unstable)",
                        action: {
                            type: "open",
                            url: "https://search.nixos.org/packages?channel=unstable&query={queryUrl}"
                        }
                    },
                    {
                        id: "windows",
                        prefix: "w ",
                        badge: "WIN",
                        glyph: "󰖯",
                        accent: "accent",
                        type: "command",
                        fetchMode: "onOpen",
                        placeholder: "Filter open windows...",
                        command: [
                            "sh", "-c",
                            "hyprctl -j clients | jq '[.[] | select(.mapped) | {"
                            + "id: .address, "
                            + "title: (if (.title | length) > 0 then .title else .class end), "
                            + "subtitle: (.class + \" · ws \" + (.workspace.id | tostring)), "
                            + "keywords: (.class + \" \" + .initialClass + \" \" + .title + \" ws\" + (.workspace.id | tostring)), "
                            + "badge: (\"WS \" + (.workspace.id | tostring)), "
                            + "icon: .class, "
                            + "preview: {"
                                + "title: (if (.title | length) > 0 then .title else .class end), "
                                + "subtitle: .class, "
                                + "badge: (\"WS \" + (.workspace.id | tostring)), "
                                + "tags: ([(\"PID \" + (.pid | tostring))] + (if .floating then [\"Floating\"] else [] end) + (if .fullscreen != 0 then [\"Fullscreen\"] else [] end)), "
                                + "body: (\"Address: \" + .address + \"\\nPress Enter to focus window\")"
                            + "}, "
                            + "action: {"
                                + "type: \"exec\", "
                                + "command: [\"sh\", \"-c\", \"if hyprctl repl \\\"return 1\\\" >/dev/null 2>&1; then [ \\\"$2\\\" -gt 0 ] 2>/dev/null && hyprctl dispatch \\\"hl.dsp.focus({ workspace = $2 })\\\" >/dev/null 2>&1; hyprctl dispatch \\\"hl.dsp.focus({ window = \\u0027address:$1\\u0027 })\\\" >/dev/null 2>&1; else [ \\\"$2\\\" -gt 0 ] 2>/dev/null && hyprctl dispatch workspace \\\"$2\\\" >/dev/null 2>&1; hyprctl dispatch focuswindow \\\"address:$1\\\" >/dev/null 2>&1; fi\", \"bowerbird-focus\", .address, (.workspace.id | tostring)]"
                            + "}"
                            + "}]'"
                        ]
                    }
                ]
            }

            property JsonObject bedtime: JsonObject {
                property bool enabled: true
                property list<int> days: [0, 1, 2, 3, 4] // Sun-Thu (0=Sun .. 6=Sat)
                property int startHour: 22
                property int startMinute: 0
                property int lowHealthHour: 23
                property int lowHealthMinute: 0
                property int endHour: 4
                property int nudgeIntervalMinutes: 15
                property int nudgeDurationMs: 7500
                property int vignetteIntervalMinutes: 3
                property int vignetteDurationMs: 6000
                property int snoozeMinutes: 15
            }

            property JsonObject privacy: JsonObject {
                property bool enabled: true
                property bool showMic: true
                property bool showScreen: true
                property bool showCamera: true
                property bool showAudioCapture: true
                property bool showRemoteDesktop: true
                property int devicePollIntervalMs: 2500
                property int cameraProbeDebounceMs: 500
                property bool showHistory: true
                property int maxHistory: 60
                property bool persistHistory: true
            }

            property JsonObject streamShield: JsonObject {
                property bool enabled: true
                property bool alwaysProtect: false
                property list<string> monitors: [] // empty = auto-detect from screen share (or pinned in UI)
                property bool fallbackAllMonitors: true
                property var rules: [
                    {
                        name: "X.com",
                        classPattern: "^(firefox|firefox-esr|firefox-nightly|librewolf|zen|zen-beta|chromium|google-chrome|brave-browser|vivaldi-stable)$",
                        titlePattern: "( / X|^(\\(\\d+\\)\\s*)?X)(\\s+[—\\-]\\s+|$)|\\son (X|Twitter):\\s|さんはXを使っています:|\\b(x\\.com|twitter\\.com)\\b"
                    }
                ]
            }

            property JsonObject audio: JsonObject {
                property int overlayWidth: 540
                property int osdHideMs: 1500
                property real maxVolume: 1.0
                property int stepPercent: 5
                property int fineStepPercent: 1
                property int maxHoldStepPercent: 10
                property list<string> toggleSinks: []
                property list<string> hiddenSinks: []
                property list<string> hiddenSources: []
            }

            property JsonObject kiwi: JsonObject {
                property int overlayWidth: 540
                property int osdHideMs: 1500
                property real step: 0.05
                property real fineStep: 0.01
                property int pollIntervalMs: 650
                property int overlayPollIntervalMs: 250
            }

            property JsonObject network: JsonObject {
                property int overlayWidth: 540
                property int vpnPollIntervalMs: 8000
            }

            property JsonObject lock: JsonObject {
                property string pamService: "login"
                property string wallpaper: ""
                property real blurStrength: 0.7
                property real dimOpacity: 0.45
                property int graceSeconds: 5
                property bool ignoreEmptyInput: true
                property bool showSeconds: false
                property bool showMedia: true
                property bool showStatusStrip: true
                property bool showNotificationsBadge: true
                property bool showPowerActions: true
            }

            property JsonObject timers: JsonObject {
                property bool playSound: true
                property string soundPath: "/run/current-system/sw/share/sounds/freedesktop/stereo/complete.oga"
            }

            property JsonObject notifications: JsonObject {
                property string position: "top-right" // top-right, top-left, bottom-right, bottom-left
                property int popupWidth: 420
                property int centerWidth: 480
                property int maxPopups: 5
                property int maxHistory: 60
                property int defaultTimeoutMs: 5000
                property int lowTimeoutMs: 3500
                property int criticalTimeoutMs: 0 // 0 = sticky until dismissed
                property bool respectAppTimeout: true
                property int minTimeoutMs: 1500
                property int maxTimeoutMs: 15000
                property bool dndAllowCritical: true
                property bool showBarPill: true
                property bool alwaysShowBarPill: false
                property bool blurWhenStreaming: true
                property string blurMode: "auto" // auto, always, off
                property bool blurInCenter: true
                property bool blurHoverReveal: false
                property bool blurShowAppName: true
                property list<string> blurExemptApps: []
            }

            property JsonObject modules: JsonObject {
                property bool bar: true
                property bool launcher: true
                property bool bedtime: true
                property bool notifications: true
                property bool osd: true
                property bool lock: true
                property bool clipboard: true
                property bool timers: true
                property bool emoji: true
            }
        }
    }
}
