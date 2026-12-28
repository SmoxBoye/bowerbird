import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services

Scope {
    id: root

    readonly property var _rawItems: [
        {
            kind: "action",
            id: "action-audio",
            title: "Volume & Audio",
            subtitle: "Adjust device & app volumes or route audio",
            glyph: "󰕾",
            accentColor: Theme.accent,
            destructive: false,
            keywords: "volume audio sound mic headset speaker device mute slider mixer"
        },
        {
            kind: "action",
            id: "action-wifi",
            title: "Wi-Fi & Network",
            subtitle: Network.wifiConnected
                ? ("Connected to " + Network.activeWifiSsid + (Network.vpnActive ? " · VPN on" : ""))
                : (Network.wiredConnected ? "Connected via Ethernet" : (Network.wifiEnabled ? "Manage Wi-Fi & VPN connections" : "Wi-Fi is off")),
            glyph: "󰤨",
            accentColor: Theme.blue,
            destructive: false,
            keywords: "wifi wi-fi wireless network internet ssid vpn wireguard ethernet connect"
        },
        {
            kind: "action",
            id: "action-bluetooth",
            title: "Bluetooth",
            subtitle: !Network.hasBluetooth
                ? "No Bluetooth adapter"
                : (Network.bluetoothEnabled ? Network.bluetoothShortStatus : "Bluetooth is off"),
            glyph: "󰂯",
            accentColor: Theme.accent,
            destructive: false,
            keywords: "bluetooth bt headphones headset mouse pair connect wireless"
        },
        {
            kind: "action",
            id: "action-caffeine",
            title: ShellState.caffeineActive ? "Disable Keep Awake" : "Enable Keep Awake (Caffeine)",
            subtitle: ShellState.caffeineActive
                ? "Allow automatic screen dim and idle lock again"
                : "Prevent hypridle from dimming or locking while active",
            glyph: ShellState.caffeineActive ? "󰛊" : "󰅶",
            accentColor: Theme.yellow,
            destructive: false,
            keywords: "caffeine keep awake stay awake idle inhibit prevent sleep lock screen"
        },
        {
            kind: "action",
            id: "action-power-saver",
            title: "Power Mode: Power Saver",
            subtitle: Power.powerProfileKey === "power-saver"
                ? "Currently active"
                : "Switch CPU profile to Power Saver",
            glyph: "󰌪",
            accentColor: Theme.green,
            destructive: false,
            keywords: "power mode profile saver battery eco low"
        },
        {
            kind: "action",
            id: "action-power-normal",
            title: "Power Mode: Normal",
            subtitle: Power.powerProfileKey === "balanced"
                ? "Currently active"
                : "Switch CPU profile to Normal (Balanced)",
            glyph: "󰾅",
            accentColor: Theme.accent,
            destructive: false,
            keywords: "power mode profile normal balanced default"
        },
        {
            kind: "action",
            id: "action-power-performance",
            title: "Power Mode: Performance",
            subtitle: Power.powerProfileKey === "performance"
                ? "Currently active"
                : "Switch CPU profile to Performance",
            glyph: "󰓅",
            accentColor: Theme.red,
            destructive: false,
            keywords: "power mode profile performance turbo fast max"
        },
        {
            kind: "action",
            id: "action-clipboard",
            title: "Clipboard History",
            subtitle: Clipboard.privacyPaused
                ? "Browse saved clips (recording paused for privacy)"
                : "Search, preview, and paste recent clipboard history (c )",
            glyph: "󰅌",
            accentColor: Theme.accent,
            destructive: false,
            keywords: "clipboard history copy paste cliphist text image c"
        },
        {
            kind: "action",
            id: "action-timers",
            title: "Timers & Countdown",
            subtitle: Timers.hasTimers
                ? (Timers.timers.length + " active timer(s) · manage or start new (t )")
                : "Start a countdown timer or Pomodoro (t 15m pasta)",
            glyph: "󱎫",
            accentColor: Theme.green,
            destructive: false,
            keywords: "timer countdown pomodoro alarm stopwatch clock t"
        },
        {
            kind: "action",
            id: "action-emoji",
            title: "Emoji & Nerd Font Picker",
            subtitle: "Search emojis and Nerd Font glyphs to copy (e )",
            glyph: "󰞅",
            accentColor: Theme.yellow,
            destructive: false,
            keywords: "emoji nerd font icon glyph symbol copy picker e"
        },
        {
            kind: "action",
            id: "action-notifications",
            title: "Sidebar & Notifications",
            subtitle: Notifications.totalCount > 0
                ? (Notifications.totalCount + " notifications" + (Notifications.dnd ? " · DND on" : "") + (Notifications.privacyBlurActive ? " · Privacy blur" : ""))
                : "Notifications, privacy, stats & calendar",
            glyph: Notifications.dnd ? "󰂛" : "󰂚",
            accentColor: Notifications.dnd ? Theme.yellow : Theme.accent,
            destructive: false,
            keywords: "sidebar notifications center calendar privacy stats history alerts messages swaync drawer"
        },
        {
            kind: "action",
            id: "action-privacy-history",
            title: "Privacy Device History",
            subtitle: Privacy.historyCount > 0
                ? (Privacy.historyCount + " recorded device access" + (Privacy.historyCount === 1 ? "" : "es"))
                : "Inspect camera, mic & screen usage history",
            glyph: "󰋚",
            accentColor: Privacy.criticalActive ? Theme.red : Theme.accent,
            destructive: false,
            keywords: "privacy device history webcam camera mic microphone screen share recording log audit"
        },
        {
            kind: "action",
            id: "action-dnd-toggle",
            title: Notifications.dnd ? "Disable Do Not Disturb" : "Enable Do Not Disturb",
            subtitle: Notifications.dnd
                ? "Resume notification popups"
                : "Silence notification popups while keeping history",
            glyph: Notifications.dnd ? "󰂚" : "󰂛",
            accentColor: Theme.yellow,
            destructive: false,
            keywords: "dnd do not disturb silence mute notifications quiet"
        },
        {
            kind: "action",
            id: "action-notif-blur-toggle",
            title: Notifications.manualPrivacyBlur ? "Disable Manual Notification Blur" : "Enable Notification Privacy Blur",
            subtitle: Notifications.streamDetected
                ? "Auto-blurred while streaming (" + Notifications.privacyBlurReason + ")"
                : (Notifications.manualPrivacyBlur
                    ? "Return to automatic streaming-only blur"
                    : "Manually blur all notification previews for privacy"),
            glyph: "󰗹",
            accentColor: Theme.red,
            destructive: false,
            keywords: "privacy blur stream streaming screen share hide notifications censor"
        },
        {
            kind: "action",
            id: "action-stream-shield-toggle",
            title: StreamShield.manualArmed ? "Stream Shield: Switch to Auto" : "Stream Shield: Arm Now",
            subtitle: StreamShield.shieldedCount > 0
                ? ("Hiding " + StreamShield.shieldedCount + " window(s) via no_screen_share · " + StreamShield.targetMonitorsSummary)
                : ("Auto-hide X.com & protected tabs on " + StreamShield.targetMonitorsSummary),
            glyph: "󰗹",
            accentColor: Theme.accent,
            destructive: false,
            keywords: "stream shield twitter x.com firefox noscreenshare no_screen_share privacy hide window obs"
        },
        {
            kind: "action",
            id: "action-notif-clear",
            title: "Clear All Notifications",
            subtitle: Notifications.totalCount > 0
                ? ("Dismiss " + Notifications.totalCount + " stored notification" + (Notifications.totalCount === 1 ? "" : "s"))
                : "No notifications to clear",
            glyph: "󰎟",
            accentColor: Theme.muted,
            destructive: false,
            keywords: "clear dismiss notifications history empty"
        },
        {
            kind: "action",
            id: "action-yaku-sheet",
            title: "Riichi Yaku Cheat Sheet",
            subtitle: "View all Riichi Mahjong yaku, tile examples, open-hand filter & score chart",
            glyph: "麻",
            accentColor: Theme.green,
            destructive: false,
            keywords: "riichi mahjong yaku cheat sheet all list reference score table"
        },
        {
            kind: "action",
            id: "action-kiwi",
            title: "Kiwi Highlight Guard",
            subtitle: "Tune highlight ceiling, floater dampening & flashbang guard",
            glyph: "󰃟",
            accentColor: Theme.green,
            destructive: false,
            keywords: "kiwi brightness glare highlight dim shader flashbang floater eye light sensitivity"
        },
        {
            kind: "action",
            id: "action-kiwi-toggle",
            title: Kiwi.enabled ? "Disable Kiwi" : "Enable Kiwi",
            subtitle: Kiwi.enabled
                ? "Fade out adaptive highlight & flashbang guard"
                : "Fade in adaptive highlight & flashbang guard (" + Kiwi.presetLabel + ")",
            glyph: Kiwi.enabled ? "󰃞" : "󰃟",
            accentColor: Kiwi.enabled ? Theme.muted : Theme.green,
            destructive: false,
            keywords: "kiwi toggle brightness glare highlight dim shader flashbang floater"
        },
        {
            kind: "action",
            id: "action-input-method",
            title: KeyboardLayout.isJapanese ? "Switch to Swedish (SE)" : "Switch to Japanese (あ)",
            subtitle: KeyboardLayout.isJapanese
                ? "Deactivate Mozc and return to Swedish layout"
                : "Activate Japanese kana/kanji input (Mozc)",
            glyph: KeyboardLayout.isJapanese ? "󰌌" : "あ",
            accentColor: Theme.accent,
            destructive: false,
            keywords: "japanese swedish language keyboard layout ime mozc kana kanji jp se あ 日本語"
        },
        {
            kind: "action",
            id: "action-lock",
            title: "Lock",
            subtitle: "Lock the screen",
            glyph: "󰌾",
            accentColor: Theme.blue,
            destructive: false,
            keywords: "lock screen hyprlock"
        },
        {
            kind: "action",
            id: "action-suspend",
            title: "Suspend",
            subtitle: "Put system to sleep",
            glyph: "󰤄",
            accentColor: Theme.blue,
            destructive: false,
            keywords: "suspend sleep hibernate"
        },
        {
            kind: "action",
            id: "action-compact",
            title: "Compact Workspaces",
            subtitle: "Renumber workspaces on focused monitor",
            glyph: "󱂬",
            accentColor: Theme.accent,
            destructive: false,
            keywords: "compact workspaces tidy renumber bowerbird"
        },
        {
            kind: "action",
            id: "action-reload",
            title: "Reload Config",
            subtitle: "Reload Bowerbird config.json",
            glyph: "󰑓",
            accentColor: Theme.accent,
            destructive: false,
            keywords: "reload config refresh theme bowerbird"
        },
        {
            kind: "action",
            id: "action-bedtime-toggle",
            title: Bedtime.dismissedTonight ? "Re-enable Bedtime" : "Dismiss Bedtime Tonight",
            subtitle: Bedtime.dismissedTonight
                ? "Turn bedtime reminders back on tonight"
                : "Silence bedtime reminders until tomorrow night",
            glyph: Bedtime.dismissedTonight ? "󰒲" : "󰒳",
            accentColor: Theme.yellow,
            destructive: false,
            keywords: "bedtime sleep dismiss skip off night reminder disable enable"
        },
        {
            kind: "action",
            id: "action-bedtime-snooze",
            title: "Snooze Bedtime (" + Config.bedtime.snoozeMinutes + "m)",
            subtitle: "Pause bedtime reminders briefly",
            glyph: "󰔟",
            accentColor: Theme.yellow,
            destructive: false,
            keywords: "bedtime snooze sleep later pause reminder"
        },
        {
            kind: "action",
            id: "action-logout",
            title: "Logout",
            subtitle: "Exit Hyprland session",
            glyph: "󰍃",
            accentColor: Theme.yellow,
            destructive: true,
            keywords: "logout sign out exit hyprland"
        },
        {
            kind: "action",
            id: "action-reboot",
            title: "Reboot",
            subtitle: "Restart the computer",
            glyph: "󰜉",
            accentColor: Theme.yellow,
            destructive: true,
            keywords: "reboot restart"
        },
        {
            kind: "action",
            id: "action-reboot-windows",
            title: "Reboot to Windows",
            subtitle: "Restart into Windows once",
            glyph: "󰖳",
            accentColor: Theme.blue,
            destructive: true,
            keywords: "windows reboot restart dualboot win os"
        },
        {
            kind: "action",
            id: "action-shutdown",
            title: "Shutdown",
            subtitle: "Power off the computer",
            glyph: "󰐥",
            accentColor: Theme.red,
            destructive: true,
            keywords: "shutdown poweroff halt turn off"
        }
    ]

    readonly property var items: {
        const out = [];
        for (let i = 0; i < _rawItems.length; i++) {
            const it = _rawItems[i];
            if (it.id === "action-clipboard" && !Config.modules.clipboard)
                continue;
            if (it.id === "action-timers" && !Config.modules.timers)
                continue;
            if (it.id === "action-emoji" && !Config.modules.emoji)
                continue;
            if ((it.id === "action-power-saver" || it.id === "action-power-normal") && !Power.powerProfilesAvailable)
                continue;
            if (it.id === "action-power-performance" && (!Power.powerProfilesAvailable || !Power.hasPerformanceProfile))
                continue;
            if (it.id === "action-bluetooth" && !Network.hasBluetooth)
                continue;
            out.push(it);
        }
        return out;
    }

    function toCmd(list) {
        const out = [];
        for (let i = 0; i < list.length; i++)
            out.push(list[i]);
        return out;
    }

    function makeScopeUnit(tag) {
        const clean = (tag || "app")
            .replace(/\.desktop$/i, "")
            .replace(/[^a-zA-Z0-9._-]/g, "_")
            .replace(/^[._-]+/, "")
            .slice(0, 40) || "app";
        const suffix = (Date.now() % 1000000).toString(36) + Math.floor(Math.random() * 1296).toString(36);
        return "app-bowerbird-" + clean + "-" + suffix + ".scope";
    }

    function launchDetached(cmd, tag, workingDir) {
        if (!cmd || cmd.length === 0)
            return;
        const unit = makeScopeUnit(tag);
        const wd = workingDir || "";
        // Isolate launched apps and commands in their own transient systemd
        // user scope under app.slice so each app gets clean cgroup accounting
        // and survives bowerbird.service stopping or restarting.
        const script =
            "unit=\"$1\"; wd=\"$2\"; shift 2; " +
            "if command -v systemd-run >/dev/null 2>&1 && [ -S \"${XDG_RUNTIME_DIR:-}/bus\" ]; then " +
                "if [ -n \"$wd\" ] && [ -d \"$wd\" ]; then " +
                    "exec systemd-run --user --scope --slice=app.slice --unit=\"$unit\" --working-directory=\"$wd\" --quiet -- \"$@\"; " +
                "else " +
                    "exec systemd-run --user --scope --slice=app.slice --unit=\"$unit\" --quiet -- \"$@\"; " +
                "fi; " +
            "else " +
                "if [ -n \"$wd\" ] && [ -d \"$wd\" ]; then cd -- \"$wd\"; fi; " +
                "exec \"$@\"; " +
            "fi";
        Quickshell.execDetached(["sh", "-c", script, "bowerbird-launch", unit, wd].concat(cmd));
    }

    Component {
        id: refreshExecComponent

        Process {
            id: execProc
            property var onDoneCallback: null
            onExited: {
                if (onDoneCallback)
                    onDoneCallback();
                execProc.destroy();
            }
        }
    }

    function _runWithRefresh(cmd, workingDir, doneFn) {
        if (!cmd || cmd.length === 0) {
            if (doneFn)
                doneFn();
            return;
        }
        const argv = (workingDir && workingDir.length > 0)
            ? ["sh", "-c", "cd -- \"$1\" && shift && exec \"$@\"", "bowerbird-exec", workingDir].concat(cmd)
            : cmd;
        const p = refreshExecComponent.createObject(root, {
            command: argv,
            onDoneCallback: doneFn
        });
        if (p)
            p.running = true;
        else if (doneFn)
            doneFn();
    }

    function _runBuiltInAction(actionId, closeFn, setQueryFn) {
        switch (actionId) {
        case "action-audio":
            closeFn();
            Qt.callLater(() => ShellState.openAudio());
            return true;
        case "action-wifi":
            closeFn();
            Qt.callLater(() => ShellState.openNetwork("wifi"));
            return true;
        case "action-bluetooth":
            closeFn();
            Qt.callLater(() => ShellState.openNetwork("bluetooth"));
            return true;
        case "action-caffeine":
            ShellState.toggleCaffeine();
            return false;
        case "action-power-saver":
            Power.setPowerProfileByName("power-saver");
            return false;
        case "action-power-normal":
            Power.setPowerProfileByName("balanced");
            return false;
        case "action-power-performance":
            Power.setPowerProfileByName("performance");
            return false;
        case "action-clipboard":
            if (setQueryFn)
                setQueryFn("c ");
            return true;
        case "action-timers":
            if (setQueryFn)
                setQueryFn("t ");
            return true;
        case "action-emoji":
            if (setQueryFn)
                setQueryFn("e ");
            return true;
        case "action-notifications":
            closeFn();
            Qt.callLater(() => ShellState.openNotifications());
            return true;
        case "action-privacy-history":
            closeFn();
            Qt.callLater(() => ShellState.openPrivacyHistory());
            return true;
        case "action-dnd-toggle":
            Notifications.toggleDnd();
            return false;
        case "action-notif-blur-toggle":
            Notifications.toggleManualBlur();
            return false;
        case "action-stream-shield-toggle":
            StreamShield.toggleManualArmed();
            return false;
        case "action-notif-clear":
            Notifications.clearAll();
            return false;
        case "action-kiwi":
            closeFn();
            Qt.callLater(() => ShellState.openKiwi());
            return true;
        case "action-yaku-sheet":
            closeFn();
            Qt.callLater(() => ShellState.openYakuSheet());
            return true;
        case "action-kiwi-toggle":
            Kiwi.toggle(true);
            return false;
        case "action-input-method":
            KeyboardLayout.toggle();
            return false;
        case "action-lock":
            if (Config.modules.lock)
                ShellState.lock(false);
            else
                launchDetached(toCmd(Config.launcher.lockCommand), "lock", "");
            return false;
        case "action-suspend":
            launchDetached(toCmd(Config.launcher.suspendCommand), "suspend", "");
            return false;
        case "action-compact":
            Workspaces.compactMonitor("");
            return false;
        case "action-reload":
            Config.reload();
            return false;
        case "action-bedtime-toggle":
            if (Bedtime.dismissedTonight)
                Bedtime.reenableTonight();
            else
                Bedtime.dismissTonight();
            return false;
        case "action-bedtime-snooze":
            Bedtime.snooze();
            return false;
        case "action-logout":
            Workspaces.exitHyprland();
            return false;
        case "action-reboot":
            launchDetached(toCmd(Config.launcher.rebootCommand), "reboot", "");
            return false;
        case "action-reboot-windows":
            launchDetached(toCmd(Config.launcher.rebootWindowsCommand), "reboot-windows", "");
            return false;
        case "action-shutdown":
            launchDetached(toCmd(Config.launcher.shutdownCommand), "shutdown", "");
            return false;
        }
        return false;
    }

    function execute(item, callbacks) {
        if (!item)
            return;

        const closeFn = (typeof callbacks === "function")
            ? callbacks
            : (callbacks && callbacks.close ? callbacks.close : () => {});
        const setQueryFn = (callbacks && callbacks.setQuery) ? callbacks.setQuery : null;
        const refreshProviderFn = (callbacks && callbacks.refreshProvider) ? callbacks.refreshProvider : null;

        if (item.kind === "calc" || item.kind === "yaku") {
            Quickshell.clipboardText = item.copyValue;
            closeFn();
            return;
        }

        if (item.kind === "emoji") {
            if (item.id)
                LauncherHistory.recordUse(item.id);
            Quickshell.clipboardText = item.copyValue;
            closeFn();
            return;
        }

        if (item.kind === "clipboard") {
            Clipboard.copyEntry(item.clipEntry);
            closeFn();
            return;
        }

        if (item.kind === "clipboard-wipe") {
            Clipboard.wipeAll();
            closeFn();
            return;
        }

        if (item.kind === "clipboard-pause") {
            Clipboard.toggleManualPause();
            closeFn();
            return;
        }

        if (item.kind === "timer-start") {
            Timers.start(item.timerSeconds, item.timerLabel);
            closeFn();
            return;
        }

        if (item.kind === "timer-item") {
            Timers.togglePause(item.timerId);
            return;
        }

        if (item.kind === "timer-cancel-all") {
            Timers.cancelAll();
            closeFn();
            return;
        }

        if (item.kind === "shell") {
            launchDetached(["sh", "-c", item.shellCmd], "shell", "");
            closeFn();
            return;
        }

        if (item.kind === "app" && item.entry) {
            LauncherHistory.recordUse(item.id);
            const cmd = toCmd(item.entry.command || []);
            if (!item.entry.runInTerminal && cmd.length > 0)
                launchDetached(cmd, item.entry.id || item.entry.name, item.entry.workingDirectory);
            else
                item.entry.execute();
            closeFn();
            return;
        }

        if (item.kind === "action") {
            LauncherHistory.recordUse(item.id);
            const alreadyClosed = _runBuiltInAction(item.id, closeFn, setQueryFn);
            if (!alreadyClosed)
                closeFn();
            return;
        }

        if (item.kind === "provider") {
            if (item.frecencyEnabled && item.id)
                LauncherHistory.recordUse(item.id);

            const act = item.providerAction;
            if (!act) {
                if (!item.keepOpen)
                    closeFn();
                return;
            }

            if (act.type === "query") {
                if (setQueryFn)
                    setQueryFn(act.text || "");
                return;
            }

            if (act.type === "copy") {
                Quickshell.clipboardText = act.text || "";
                if (!item.keepOpen)
                    closeFn();
                if (item.refreshAfter && refreshProviderFn)
                    refreshProviderFn(item.providerId);
                return;
            }

            if (act.type === "open") {
                const targetUrl = String(act.url || "").trim();
                if (/^(https?:\/\/|mailto:)/i.test(targetUrl))
                    launchDetached(["xdg-open", targetUrl], item.providerId || "open", "");
                else if (targetUrl.length > 0)
                    console.warn("[LauncherActions] Blocked unsupported URL scheme for xdg-open:", targetUrl);
                if (!item.keepOpen)
                    closeFn();
                if (item.refreshAfter && refreshProviderFn)
                    refreshProviderFn(item.providerId);
                return;
            }

            if (act.type === "action") {
                const alreadyClosed = _runBuiltInAction(act.actionId, closeFn, setQueryFn);
                if (!alreadyClosed && !item.keepOpen)
                    closeFn();
                if (item.refreshAfter && refreshProviderFn)
                    refreshProviderFn(item.providerId);
                return;
            }

            // Default: exec
            if (act.command && act.command.length > 0) {
                if (item.refreshAfter && refreshProviderFn) {
                    const pid = item.providerId;
                    _runWithRefresh(act.command, act.workingDir || "", () => refreshProviderFn(pid));
                } else {
                    launchDetached(act.command, item.providerId || "provider", act.workingDir || "");
                }
            }

            if (!item.keepOpen)
                closeFn();
        }
    }
}
