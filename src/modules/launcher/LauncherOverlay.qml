import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.config
import qs.services
import "Calculator.js" as Calc
import "RiichiYaku.js" as Riichi

PanelWindow {
    id: root

    property ShellScreen activeScreen: pickFocusedScreen()
    property bool shown: false
    property bool grabbingFocus: false

    readonly property string monitorName: activeScreen ? activeScreen.name : ""
    readonly property real uiScale: Theme.scaleForScreen(activeScreen, monitorName)

    property string queryText: ""
    property int selectedIndex: 0
    property var pendingAction: null
    property bool confirmArmed: false
    property real confirmProgress: 0
    property double openTimestamp: 0

    function pickFocusedScreen() {
        const focusedName = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
        const screens = Quickshell.screens;
        if (focusedName) {
            for (let i = 0; i < screens.length; i++) {
                if (screens[i] && screens[i].name === focusedName)
                    return screens[i];
            }
        }
        return screens.length > 0 ? screens[0] : null;
    }

    function open() {
        activeScreen = pickFocusedScreen();
        openTimestamp = Date.now();
        searchInput.text = "";
        queryText = "";
        selectedIndex = 0;
        cancelConfirm();
        // Briefly take Exclusive focus on map so typing works immediately even
        // if the cursor is elsewhere, then relax to OnDemand so focusing/pasting
        // on another monitor works normally while open.
        grabbingFocus = true;
        shown = true;
        releaseFocusGrabTimer.restart();
        searchInput.forceActiveFocus();
        Qt.callLater(() => searchInput.forceActiveFocus());
    }

    Timer {
        id: releaseFocusGrabTimer
        interval: 60
        repeat: false
        onTriggered: root.grabbingFocus = false
    }

    visible: shown
    screen: activeScreen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: !shown
        ? WlrKeyboardFocus.None
        : (grabbingFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)
    WlrLayershell.namespace: "bowerbird-launcher"
    exclusionMode: ExclusionMode.Ignore

    Connections {
        target: ShellState
        function onLauncherOpenChanged() {
            if (ShellState.launcherOpen)
                root.open();
            else {
                releaseFocusGrabTimer.stop();
                root.grabbingFocus = false;
                root.cancelConfirm();
                root.shown = false;
            }
        }
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"

    readonly property string activeMode: {
        if (queryText.startsWith("="))
            return "calc";
        if (queryText.startsWith(":"))
            return "actions";
        if (queryText.startsWith(">"))
            return "shell";
        if (/^(mj\s|yaku(\s|$))/i.test(queryText))
            return "yaku";
        return "all";
    }

    readonly property string strippedQuery: {
        if (activeMode === "yaku")
            return queryText.replace(/^(mj|yaku)\s*/i, "").trim();
        if (activeMode !== "all")
            return queryText.slice(1).trim();
        return queryText.trim();
    }

    function yakuTierColor(tier) {
        if (tier === "yakuman")
            return Theme.red;
        if (tier === "6" || tier === "special")
            return Theme.yellow;
        if (tier === "3")
            return Theme.green;
        if (tier === "2")
            return Theme.accent;
        return Theme.blue;
    }

    function tileSuitColor(suit) {
        if (suit === "m" || suit === "dragon-red")
            return Theme.red;
        if (suit === "p")
            return Theme.accent;
        if (suit === "s" || suit === "dragon-green")
            return Theme.green;
        if (suit === "dragon-white")
            return "#e2e8f0";
        return Theme.blue;
    }

    function makeYakuResult(hit) {
        const y = hit.item;
        const accent = yakuTierColor(y.tier);
        const titleStr = y.category === "score"
            ? y.romaji
            : (y.romaji + " · " + y.english + (y.jp ? (" (" + y.jp + ")") : ""));
        return {
            kind: "yaku",
            id: y.id,
            title: titleStr,
            subtitle: y.summary,
            icon: "",
            glyph: y.glyph || "麻",
            accentColor: accent,
            destructive: false,
            badge: hit.badge,
            copyValue: hit.copyValue,
            yakuItem: y,
            tileGroups: hit.tileGroups,
            score: hit.score,
            frecency: 0
        };
    }

    readonly property var selectedResult: (results.length > 0 && selectedIndex >= 0 && selectedIndex < results.length)
        ? results[selectedIndex]
        : null

    readonly property var builtInActions: [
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

    function scoreMatch(needle, primary, secondary) {
        if (!needle)
            return 1;
        const q = needle.toLowerCase();
        const p = (primary || "").toLowerCase();
        const s = (secondary || "").toLowerCase();

        if (p === q)
            return 1000;
        if (p.startsWith(q))
            return 850 - Math.min(50, p.length * 0.5);

        const words = p.split(/[\s\-_]+/);
        for (let i = 0; i < words.length; i++) {
            if (words[i].startsWith(q))
                return 700 - i * 10;
        }

        const pIdx = p.indexOf(q);
        if (pIdx >= 0)
            return 550 - Math.min(50, pIdx);

        if (s.includes(q))
            return 380;

        // Fuzzy subsequence match on primary
        let qi = 0;
        for (let pi = 0; pi < p.length && qi < q.length; pi++) {
            if (p[pi] === q[qi])
                qi++;
        }
        if (qi === q.length)
            return 220 - Math.min(50, p.length);

        return 0;
    }

    readonly property var results: {
        if (!shown)
            return [];
        const _historyRev = LauncherHistory.revision;
        const now = openTimestamp > 0 ? openTimestamp : Date.now();
        const mode = activeMode;
        const q = strippedQuery;
        const maxItems = Math.max(1, Config.launcher.maxResults);
        const list = [];

        // 1. Calculator
        if (mode === "calc" || (mode === "all" && q.length > 0)) {
            const calc = Calc.evaluate(q, mode === "calc");
            if (calc) {
                list.push({
                    kind: "calc",
                    id: "calc-result",
                    title: "= " + calc.formatted,
                    subtitle: calc.expression + "  ·  Enter to copy",
                    icon: "",
                    glyph: "󰃬",
                    accentColor: Theme.green,
                    destructive: false,
                    copyValue: calc.formatted,
                    score: 10000,
                    frecency: 0
                });
            }
            if (mode === "calc")
                return list;
        }

        // 2. Shell runner (> command)
        if (mode === "shell") {
            if (q.length > 0) {
                list.push({
                    kind: "shell",
                    id: "shell-exec",
                    title: q,
                    subtitle: "Run command detached",
                    icon: "",
                    glyph: "󰆍",
                    accentColor: Theme.accent,
                    destructive: false,
                    shellCmd: q,
                    score: 10000,
                    frecency: 0
                });
            }
            return list;
        }

        // 2b. Riichi Mahjong Yaku & Score Reference (mj / yaku prefix)
        if (mode === "yaku") {
            const wantsSheet = q.length === 0 || /^(all|sheet|cheat|list|full|overview)/i.test(q);
            if (wantsSheet) {
                list.push({
                    kind: "action",
                    id: "action-yaku-sheet",
                    title: "Open Full Yaku Cheat Sheet",
                    subtitle: "View all yaku by Han tier, open-hand filter, tile examples & score table",
                    icon: "",
                    glyph: "麻",
                    accentColor: Theme.green,
                    destructive: false,
                    score: 10000,
                    frecency: 0
                });
            }
            const yakuCap = Math.min(maxItems, wantsSheet ? 5 : 6);
            const hits = Riichi.search(q, true, yakuCap);
            for (let yi = 0; yi < hits.length; yi++)
                list.push(makeYakuResult(hits[yi]));
            return list;
        }

        // 2c. Unified Mahjong lookup for distinctive terms (no prefix needed)
        if (mode === "all" && q.length >= 3) {
            const uHits = Riichi.search(q, false, 4);
            for (let ui = 0; ui < uHits.length; ui++)
                list.push(makeYakuResult(uHits[ui]));
        }

        // 3. Built-in Actions (: prefix or unified search)
        if (mode === "actions" || (mode === "all" && q.length > 0)) {
            for (let i = 0; i < builtInActions.length; i++) {
                const act = builtInActions[i];
                const sc = mode === "actions" && q.length === 0
                    ? (500 - i)
                    : scoreMatch(q, act.title, act.keywords + " " + act.subtitle);
                if (sc > 0) {
                    const frecency = LauncherHistory.scoreFor(act.id, now);
                    list.push({
                        kind: "action",
                        id: act.id,
                        title: act.title,
                        subtitle: act.subtitle,
                        icon: "",
                        glyph: act.glyph,
                        accentColor: act.accentColor,
                        destructive: act.destructive,
                        score: sc + LauncherHistory.boostForScore(frecency),
                        frecency: frecency
                    });
                }
            }
            if (mode === "actions") {
                list.sort((a, b) => b.score - a.score || b.frecency - a.frecency || a.title.localeCompare(b.title));
                return list.slice(0, maxItems);
            }
        }

        // 4. Desktop Applications (defer iconPath resolution until after slicing to maxItems)
        const apps = DesktopEntries.applications.values;
        for (let j = 0; j < apps.length; j++) {
            const entry = apps[j];
            if (!entry || entry.noDisplay || !entry.name)
                continue;
            const extra = (entry.genericName || "") + " " + (entry.comment || "") + " "
                + (entry.keywords ? entry.keywords.join(" ") : "") + " " + (entry.id || "");
            const sc = q.length === 0 ? 100 : scoreMatch(q, entry.name, extra);
            if (sc > 0) {
                const appId = "app-" + (entry.id || entry.name);
                const frecency = LauncherHistory.scoreFor(appId, now);
                list.push({
                    kind: "app",
                    id: appId,
                    title: entry.name,
                    subtitle: entry.genericName || entry.comment || "",
                    icon: "",
                    glyph: "󰣆",
                    accentColor: Theme.fg,
                    destructive: false,
                    entry: entry,
                    score: q.length === 0 ? frecency : sc + LauncherHistory.boostForScore(frecency),
                    frecency: frecency
                });
            }
        }

        if (q.length === 0)
            list.sort((a, b) => b.frecency - a.frecency || a.title.localeCompare(b.title));
        else
            list.sort((a, b) => b.score - a.score || b.frecency - a.frecency || a.title.localeCompare(b.title));

        const top = list.slice(0, maxItems);
        for (let k = 0; k < top.length; k++) {
            const item = top[k];
            if (item.kind === "app" && item.entry && item.entry.icon)
                item.icon = Quickshell.iconPath(item.entry.icon, true) || "";
        }
        return top;
    }

    onQueryTextChanged: {
        selectedIndex = 0;
        cancelConfirm();
    }

    function close() {
        cancelConfirm();
        ShellState.launcherOpen = false;
    }

    function cancelConfirm() {
        confirmArmTimer.stop();
        confirmProgressAnim.stop();
        pendingAction = null;
        confirmArmed = false;
        confirmProgress = 0;
    }

    function armConfirm(item) {
        pendingAction = item;
        confirmArmed = false;
        confirmProgress = 0;
        confirmArmTimer.interval = Math.max(300, Config.launcher.confirmDelayMs);
        confirmArmTimer.restart();
        confirmProgressAnim.duration = confirmArmTimer.interval;
        confirmProgressAnim.restart();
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
                "if [ -n \"$wd\" ] && [ -d \"$wd\" ]; then cd \"$wd\"; fi; " +
                "exec \"$@\"; " +
            "fi";
        Quickshell.execDetached(["sh", "-c", script, "bowerbird-launch", unit, wd].concat(cmd));
    }

    function runItem(item) {
        if (!item)
            return;

        if (item.kind === "calc" || item.kind === "yaku") {
            Quickshell.clipboardText = item.copyValue;
            close();
            return;
        }

        if (item.kind === "shell") {
            launchDetached(["sh", "-c", item.shellCmd], "shell", "");
            close();
            return;
        }

        if (item.kind === "app" && item.entry) {
            LauncherHistory.recordUse(item.id);
            const cmd = toCmd(item.entry.command || []);
            if (!item.entry.runInTerminal && cmd.length > 0)
                launchDetached(cmd, item.entry.id || item.entry.name, item.entry.workingDirectory);
            else
                item.entry.execute();
            close();
            return;
        }

        if (item.kind === "action") {
            LauncherHistory.recordUse(item.id);
            switch (item.id) {
            case "action-audio":
                close();
                Qt.callLater(() => ShellState.openAudio());
                return;
            case "action-notifications":
                close();
                Qt.callLater(() => ShellState.openNotifications());
                return;
            case "action-dnd-toggle":
                Notifications.toggleDnd();
                close();
                return;
            case "action-notif-blur-toggle":
                Notifications.toggleManualBlur();
                close();
                return;
            case "action-stream-shield-toggle":
                StreamShield.toggleManualArmed();
                close();
                return;
            case "action-notif-clear":
                Notifications.clearAll();
                close();
                return;
            case "action-kiwi":
                close();
                Qt.callLater(() => ShellState.openKiwi());
                return;
            case "action-yaku-sheet":
                close();
                Qt.callLater(() => ShellState.openYakuSheet());
                return;
            case "action-kiwi-toggle":
                Kiwi.toggle(true);
                close();
                return;
            case "action-input-method":
                KeyboardLayout.toggle();
                close();
                return;
            case "action-lock":
                launchDetached(toCmd(Config.launcher.lockCommand), "lock", "");
                break;
            case "action-suspend":
                launchDetached(toCmd(Config.launcher.suspendCommand), "suspend", "");
                break;
            case "action-compact":
                Workspaces.compactMonitor("");
                break;
            case "action-reload":
                Config.reload();
                break;
            case "action-bedtime-toggle":
                if (Bedtime.dismissedTonight)
                    Bedtime.reenableTonight();
                else
                    Bedtime.dismissTonight();
                break;
            case "action-bedtime-snooze":
                Bedtime.snooze();
                break;
            case "action-logout":
                Workspaces.exitHyprland();
                break;
            case "action-reboot":
                launchDetached(toCmd(Config.launcher.rebootCommand), "reboot", "");
                break;
            case "action-reboot-windows":
                launchDetached(toCmd(Config.launcher.rebootWindowsCommand), "reboot-windows", "");
                break;
            case "action-shutdown":
                launchDetached(toCmd(Config.launcher.shutdownCommand), "shutdown", "");
                break;
            }
            close();
        }
    }

    function activateItem(item) {
        if (!item)
            return;
        if (item.destructive) {
            if (pendingAction && pendingAction.id === item.id) {
                if (confirmArmed)
                    runItem(pendingAction);
                return;
            }
            armConfirm(item);
            return;
        }
        runItem(item);
    }

    function handleEnter() {
        if (pendingAction !== null) {
            // Ignore accidental rapid double-Enter while arming cooldown is active.
            if (!confirmArmed)
                return;
            runItem(pendingAction);
            return;
        }
        if (results.length > 0 && selectedIndex >= 0 && selectedIndex < results.length)
            activateItem(results[selectedIndex]);
    }

    function handleEscape() {
        if (pendingAction !== null) {
            cancelConfirm();
            return;
        }
        close();
    }

    function moveSelection(delta) {
        if (results.length === 0)
            return;
        cancelConfirm();
        selectedIndex = (selectedIndex + delta + results.length) % results.length;
    }

    Timer {
        id: confirmArmTimer
        interval: Math.max(300, Config.launcher.confirmDelayMs)
        repeat: false
        onTriggered: root.confirmArmed = true
    }

    NumberAnimation {
        id: confirmProgressAnim
        target: root
        property: "confirmProgress"
        from: 0
        to: 1
        duration: Math.max(300, Config.launcher.confirmDelayMs)
        easing.type: Easing.Linear
    }

    Component.onCompleted: {
        // Warm up DesktopEntries index in background so the first search is instant.
        const _ = DesktopEntries.applications.values.length;
        if (ShellState.launcherOpen)
            open();
    }

    // Dim backdrop — clicking outside card dismisses launcher
    Rectangle {
        anchors.fill: parent
        color: "#730f1018"

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    // Centered Spotlight-style card
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.round(Config.launcher.width * root.uiScale)
        height: cardColumn.implicitHeight + Math.round(24 * root.uiScale)
        color: Theme.bg
        radius: Math.round((Theme.radius + 4) * root.uiScale)
        border.width: 1
        border.color: root.pendingAction ? root.pendingAction.accentColor : Theme.muted

        Behavior on border.color {
            ColorAnimation { duration: Theme.animFast }
        }

        // Absorb clicks inside the card so they don't hit the scrim
        MouseArea {
            anchors.fill: parent
            onClicked: searchInput.forceActiveFocus()
        }

        ColumnLayout {
            id: cardColumn
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: Math.round(12 * root.uiScale)
            }
            spacing: Math.round(8 * root.uiScale)

            // Search input row
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.round(46 * root.uiScale)
                radius: Math.round(Theme.radius * root.uiScale)
                color: Theme.surface

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: Math.round(14 * root.uiScale)
                        rightMargin: Math.round(14 * root.uiScale)
                    }
                    spacing: Math.round(10 * root.uiScale)

                    Text {
                        text: {
                            if (root.activeMode === "calc")
                                return "󰃬";
                            if (root.activeMode === "actions")
                                return "󰌌";
                            if (root.activeMode === "shell")
                                return "󰆍";
                            if (root.activeMode === "yaku")
                                return "麻";
                            return "󰍉";
                        }
                        color: {
                            if (root.activeMode === "calc")
                                return Theme.green;
                            if (root.activeMode === "actions")
                                return Theme.yellow;
                            if (root.activeMode === "shell")
                                return Theme.accent;
                            if (root.activeMode === "yaku")
                                return Theme.green;
                            return Theme.accent;
                        }
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 4) * root.uiScale)
                            bold: root.activeMode === "yaku"
                        }
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        color: Theme.fg
                        selectionColor: Theme.muted
                        selectedTextColor: Theme.fg
                        clip: true
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
                        }

                        onTextChanged: root.queryText = text

                        Keys.onEscapePressed: root.handleEscape()
                        Keys.onReturnPressed: root.handleEnter()
                        Keys.onEnterPressed: root.handleEnter()
                        Keys.onDownPressed: root.moveSelection(1)
                        Keys.onUpPressed: root.moveSelection(-1)
                        Keys.onTabPressed: root.moveSelection(1)
                        Keys.onBacktabPressed: root.moveSelection(-1)
                        Keys.onPressed: event => {
                            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_J) {
                                root.moveSelection(1);
                                event.accepted = true;
                            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_K) {
                                root.moveSelection(-1);
                                event.accepted = true;
                            }
                        }

                        Text {
                            visible: searchInput.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Search apps, math, yaku (mj ), or commands..."
                            color: Theme.muted
                            font: searchInput.font
                        }
                    }

                    // Clickable "All Yaku" shortcut pill inside YAKU mode
                    Rectangle {
                        visible: root.activeMode === "yaku"
                        implicitHeight: Math.round(24 * root.uiScale)
                        implicitWidth: sheetBtnLbl.implicitWidth + Math.round(14 * root.uiScale)
                        radius: Math.round(5 * root.uiScale)
                        color: sheetBtnHover.hovered ? Theme.green : Theme.bg
                        border.width: 1
                        border.color: Theme.green

                        Text {
                            id: sheetBtnLbl
                            anchors.centerIn: parent
                            text: "All Yaku"
                            color: sheetBtnHover.hovered ? Theme.bg : Theme.green
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                bold: true
                            }
                        }

                        HoverHandler {
                            id: sheetBtnHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        TapHandler {
                            acceptedButtons: Qt.LeftButton
                            onTapped: {
                                root.close();
                                Qt.callLater(() => ShellState.openYakuSheet());
                            }
                        }
                    }

                    Rectangle {
                        visible: root.activeMode !== "all"
                        implicitHeight: Math.round(22 * root.uiScale)
                        implicitWidth: modeBadge.implicitWidth + Math.round(14 * root.uiScale)
                        radius: Math.round(4 * root.uiScale)
                        color: Theme.bg

                        Text {
                            id: modeBadge
                            anchors.centerIn: parent
                            text: {
                                if (root.activeMode === "calc")
                                    return "CALC";
                                if (root.activeMode === "actions")
                                    return "CMD";
                                if (root.activeMode === "yaku")
                                    return "YAKU";
                                return "RUN";
                            }
                            color: {
                                if (root.activeMode === "calc" || root.activeMode === "yaku")
                                    return Theme.green;
                                if (root.activeMode === "actions")
                                    return Theme.yellow;
                                return Theme.accent;
                            }
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                bold: true
                            }
                        }
                    }
                }
            }

            // Results list
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Math.round(3 * root.uiScale)

                Repeater {
                    model: root.results

                    Rectangle {
                        id: resultRow
                        required property var modelData
                        required property int index

                        readonly property bool isSelected: index === root.selectedIndex

                        Layout.fillWidth: true
                        implicitHeight: Math.round(46 * root.uiScale)
                        radius: Math.round(Theme.radius * root.uiScale)
                        color: isSelected
                            ? Theme.surface
                            : (rowHover.hovered ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.55) : "transparent")

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        RowLayout {
                            anchors {
                                fill: parent
                                leftMargin: Math.round(12 * root.uiScale)
                                rightMargin: Math.round(12 * root.uiScale)
                            }
                            spacing: Math.round(12 * root.uiScale)

                            Item {
                                implicitWidth: Math.round(24 * root.uiScale)
                                implicitHeight: Math.round(24 * root.uiScale)

                                IconImage {
                                    id: appIcon
                                    anchors.centerIn: parent
                                    visible: resultRow.modelData.icon !== "" && status !== Image.Error
                                    source: resultRow.modelData.icon
                                    implicitSize: Math.round(22 * root.uiScale)
                                    asynchronous: true
                                    mipmap: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !appIcon.visible
                                    text: resultRow.modelData.glyph
                                    color: resultRow.modelData.accentColor
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round((Theme.fontSize + 4) * root.uiScale)
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: resultRow.modelData.title
                                    color: resultRow.modelData.kind === "calc"
                                        ? Theme.green
                                        : (resultRow.modelData.destructive ? resultRow.modelData.accentColor : Theme.fg)
                                    elide: Text.ElideRight
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                                        bold: resultRow.isSelected || resultRow.modelData.kind === "calc"
                                    }
                                }

                                Text {
                                    visible: resultRow.modelData.subtitle !== ""
                                    Layout.fillWidth: true
                                    text: resultRow.modelData.subtitle
                                    color: Theme.muted
                                    elide: Text.ElideRight
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                    }
                                }
                            }

                            // Han / rule badge pill on Riichi Mahjong rows
                            Rectangle {
                                visible: resultRow.modelData.kind === "yaku" && !!resultRow.modelData.badge
                                implicitHeight: Math.round(22 * root.uiScale)
                                implicitWidth: yakuRowBadge.implicitWidth + Math.round(12 * root.uiScale)
                                radius: Math.round(5 * root.uiScale)
                                color: Qt.rgba(resultRow.modelData.accentColor.r, resultRow.modelData.accentColor.g, resultRow.modelData.accentColor.b, 0.16)
                                border.width: 1
                                border.color: Qt.rgba(resultRow.modelData.accentColor.r, resultRow.modelData.accentColor.g, resultRow.modelData.accentColor.b, 0.5)

                                Text {
                                    id: yakuRowBadge
                                    anchors.centerIn: parent
                                    text: resultRow.modelData.badge || ""
                                    color: resultRow.modelData.accentColor
                                    font {
                                        family: Theme.fontFamily
                                        pixelSize: Math.round(Math.max(10, Theme.fontSizeSmall - 1) * root.uiScale)
                                        bold: true
                                    }
                                }
                            }

                            Text {
                                visible: resultRow.isSelected
                                text: (resultRow.modelData.kind === "calc" || resultRow.modelData.kind === "yaku")
                                    ? "󰆏"
                                    : (resultRow.modelData.destructive ? "󰀪" : "󰌑")
                                color: resultRow.modelData.destructive ? resultRow.modelData.accentColor : Theme.muted
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                                }
                            }
                        }

                        HoverHandler {
                            id: rowHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        TapHandler {
                            acceptedButtons: Qt.LeftButton
                            onTapped: {
                                root.selectedIndex = resultRow.index;
                                root.activateItem(resultRow.modelData);
                            }
                        }
                    }
                }

                Text {
                    visible: root.results.length === 0
                    Layout.fillWidth: true
                    Layout.topMargin: Math.round(12 * root.uiScale)
                    Layout.bottomMargin: Math.round(12 * root.uiScale)
                    horizontalAlignment: Text.AlignHCenter
                    text: root.activeMode === "calc"
                        ? "Type an expression, e.g. 2+2*5 or sqrt(144)"
                        : (root.activeMode === "shell"
                            ? "Type a shell command to run"
                            : (root.activeMode === "yaku"
                                ? "Try: flush, 2 han open, yakuman, furiten, or 3 han 40 fu"
                                : "No matches"))
                    color: Theme.muted
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                    }
                }
            }

            // Rich detail + styled mini-tile preview card when a Riichi Mahjong item is selected
            Rectangle {
                id: yakuPreview
                readonly property var sel: root.selectedResult
                readonly property var yaku: (sel && sel.kind === "yaku") ? sel.yakuItem : null
                readonly property var groups: (sel && sel.kind === "yaku" && sel.tileGroups) ? sel.tileGroups : []

                visible: yaku !== null && root.pendingAction === null
                Layout.fillWidth: true
                implicitHeight: yakuPrevCol.implicitHeight + Math.round(22 * root.uiScale)
                radius: Math.round(Theme.radius * root.uiScale)
                color: Theme.surface
                border.width: 1
                border.color: sel ? Qt.rgba(sel.accentColor.r, sel.accentColor.g, sel.accentColor.b, 0.55) : Theme.muted

                ColumnLayout {
                    id: yakuPrevCol
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: Math.round(11 * root.uiScale)
                    }
                    spacing: Math.round(8 * root.uiScale)

                    // Header: Title + Japanese kana/kanji + Han badge
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(8 * root.uiScale)

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(2 * root.uiScale)

                            Text {
                                Layout.fillWidth: true
                                text: yakuPreview.yaku
                                    ? (yakuPreview.yaku.category === "score"
                                        ? yakuPreview.yaku.romaji
                                        : (yakuPreview.yaku.romaji + "  ·  " + yakuPreview.yaku.english))
                                    : ""
                                color: Qt.lighter(Theme.fg, 1.15)
                                elide: Text.ElideRight
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
                                    bold: true
                                }
                            }

                            Text {
                                visible: !!yakuPreview.yaku && yakuPreview.yaku.jp !== ""
                                Layout.fillWidth: true
                                text: yakuPreview.yaku
                                    ? (yakuPreview.yaku.jp + (yakuPreview.yaku.kana ? ("  ·  " + yakuPreview.yaku.kana) : ""))
                                    : ""
                                color: Theme.muted
                                elide: Text.ElideRight
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                }
                            }
                        }

                        Rectangle {
                            visible: !!yakuPreview.sel && !!yakuPreview.sel.badge
                            implicitHeight: Math.round(24 * root.uiScale)
                            implicitWidth: prevBadgeTxt.implicitWidth + Math.round(14 * root.uiScale)
                            radius: Math.round(6 * root.uiScale)
                            color: yakuPreview.sel
                                ? Qt.rgba(yakuPreview.sel.accentColor.r, yakuPreview.sel.accentColor.g, yakuPreview.sel.accentColor.b, 0.2)
                                : Theme.bg
                            border.width: 1
                            border.color: yakuPreview.sel ? yakuPreview.sel.accentColor : Theme.muted

                            Text {
                                id: prevBadgeTxt
                                anchors.centerIn: parent
                                text: yakuPreview.sel ? (yakuPreview.sel.badge || "") : ""
                                color: yakuPreview.sel ? yakuPreview.sel.accentColor : Theme.fg
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                    bold: true
                                }
                            }
                        }
                    }

                    // Styled mini Mahjong tile chips grouped by meld
                    Flow {
                        visible: yakuPreview.groups.length > 0
                        Layout.fillWidth: true
                        spacing: Math.round(10 * root.uiScale)

                        Repeater {
                            model: yakuPreview.groups

                            Row {
                                id: meldRow
                                required property var modelData
                                spacing: Math.round(2 * root.uiScale)

                                Repeater {
                                    model: meldRow.modelData

                                    Rectangle {
                                        id: tileChip
                                        required property var modelData
                                        readonly property color suitCol: root.tileSuitColor(modelData.suit)

                                        implicitWidth: Math.max(Math.round(26 * root.uiScale), tileLbl.implicitWidth + Math.round(10 * root.uiScale))
                                        implicitHeight: Math.round(30 * root.uiScale)
                                        radius: Math.round(5 * root.uiScale)
                                        color: Theme.bg
                                        border.width: 1
                                        border.color: Qt.rgba(suitCol.r, suitCol.g, suitCol.b, 0.55)

                                        // Subtle bottom tile-back ridge for crisp mahjong tile feel
                                        Rectangle {
                                            anchors {
                                                left: parent.left
                                                right: parent.right
                                                bottom: parent.bottom
                                                leftMargin: 2
                                                rightMargin: 2
                                                bottomMargin: 1
                                            }
                                            height: Math.max(2, Math.round(2 * root.uiScale))
                                            radius: 1
                                            color: tileChip.suitCol
                                            opacity: 0.7
                                        }

                                        Text {
                                            id: tileLbl
                                            anchors {
                                                horizontalCenter: parent.horizontalCenter
                                                verticalCenter: parent.verticalCenter
                                                verticalCenterOffset: -Math.round(1 * root.uiScale)
                                            }
                                            text: tileChip.modelData.label
                                            color: tileChip.suitCol
                                            font {
                                                family: Theme.fontFamily
                                                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                                bold: true
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Full rules, edge-case notes, or Ron/Tsumo payout breakdown
                    Text {
                        Layout.fillWidth: true
                        text: yakuPreview.yaku ? yakuPreview.yaku.details : ""
                        color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.92)
                        wrapMode: Text.Wrap
                        lineHeight: 1.22
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        }
                    }
                }
            }

            // Armed destructive confirmation bar (blocks accidental double-Enter during cooldown)
            Rectangle {
                visible: root.pendingAction !== null
                Layout.fillWidth: true
                implicitHeight: Math.round(44 * root.uiScale)
                radius: Math.round(Theme.radius * root.uiScale)
                color: Theme.surface
                clip: true

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: Math.round(12 * root.uiScale)
                        rightMargin: Math.round(12 * root.uiScale)
                    }
                    spacing: Math.round(10 * root.uiScale)

                    Text {
                        text: root.pendingAction ? root.pendingAction.glyph : ""
                        color: root.pendingAction ? root.pendingAction.accentColor : Theme.red
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 3) * root.uiScale)
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.pendingAction ? ("Confirm " + root.pendingAction.title + "?") : ""
                        color: Theme.fg
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            bold: true
                        }
                    }

                    Rectangle {
                        implicitHeight: Math.round(26 * root.uiScale)
                        implicitWidth: confirmBtnText.implicitWidth + Math.round(18 * root.uiScale)
                        radius: Math.round(6 * root.uiScale)
                        color: root.confirmArmed
                            ? (root.pendingAction ? root.pendingAction.accentColor : Theme.red)
                            : Theme.bg

                        Text {
                            id: confirmBtnText
                            anchors.centerIn: parent
                            text: root.confirmArmed ? "Enter to confirm" : "Hold on..."
                            color: root.confirmArmed ? Theme.bg : Theme.muted
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                bold: true
                            }
                        }

                        HoverHandler {
                            cursorShape: root.confirmArmed ? Qt.PointingHandCursor : Qt.ArrowCursor
                        }

                        TapHandler {
                            enabled: root.confirmArmed
                            acceptedButtons: Qt.LeftButton
                            onTapped: root.runItem(root.pendingAction)
                        }
                    }
                }

                // Cooldown progress bar along bottom edge
                Rectangle {
                    anchors {
                        left: parent.left
                        bottom: parent.bottom
                    }
                    height: Math.max(2, Math.round(3 * root.uiScale))
                    width: parent.width * root.confirmProgress
                    color: root.pendingAction ? root.pendingAction.accentColor : Theme.red
                }
            }

            // Footer hints (hidden while confirmation banner is active)
            RowLayout {
                visible: root.pendingAction === null
                Layout.fillWidth: true
                Layout.topMargin: Math.round(2 * root.uiScale)
                Layout.leftMargin: Math.round(4 * root.uiScale)
                Layout.rightMargin: Math.round(4 * root.uiScale)

                Text {
                    text: "= math  ·  : actions  ·  > shell  ·  mj yaku"
                    color: Theme.muted
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: "↑↓ navigate  ·  ↵ run  ·  esc close"
                    color: Theme.muted
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                    }
                }
            }
        }
    }
}
