import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import "Calculator.js" as Calc
import "RiichiYaku.js" as Riichi
import "EmojiData.js" as EmojiData

PanelWindow {
    id: root

    property ShellScreen activeScreen: ShellState.pickFocusedScreen()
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

    LauncherActions {
        id: launcherActions
    }

    LauncherProviders {
        id: launcherProviders
    }

    function open() {
        activeScreen = ShellState.pickFocusedScreen();
        openTimestamp = Date.now();
        const initQ = ShellState.launcherInitialQuery || "";
        searchInput.text = initQ;
        queryText = initQ;
        selectedIndex = 0;
        resultsFlick.contentY = 0;
        cancelConfirm();
        launcherProviders.onLauncherOpened();
        if (Config.modules.clipboard && /^(c\s|clip(\s|$))/i.test(initQ))
            Clipboard.refresh();
        // Briefly take Exclusive focus on map so typing works immediately even
        // if the cursor is elsewhere, then relax to OnDemand so focusing/pasting
        // on another monitor works normally while open.
        grabbingFocus = true;
        shown = true;
        releaseFocusGrabTimer.restart();
        searchInput.forceActiveFocus();
        Qt.callLater(() => {
            searchInput.forceActiveFocus();
            searchInput.cursorPosition = searchInput.text.length;
        });
    }

    Timer {
        id: releaseFocusGrabTimer
        interval: 60
        repeat: false
        onTriggered: root.grabbingFocus = false
    }

    visible: shown && activeScreen !== null
    screen: activeScreen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: !shown
        ? WlrKeyboardFocus.None
        : (grabbingFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)
    WlrLayershell.namespace: "bowerbird-launcher"
    exclusionMode: ExclusionMode.Ignore

    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (root.shown) {
                root.activeScreen = ShellState.pickFocusedScreen();
                if (!root.activeScreen)
                    root.close();
            }
        }
    }

    Connections {
        target: ShellState
        function onLauncherOpenChanged() {
            if (ShellState.launcherOpen)
                root.open();
            else {
                releaseFocusGrabTimer.stop();
                root.grabbingFocus = false;
                root.cancelConfirm();
                Clipboard.clearPreview(true);
                ShellState.launcherInitialQuery = "";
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

    readonly property var matchedProviderHit: launcherProviders.matchPrefix(queryText)
    readonly property var activeProvider: matchedProviderHit ? matchedProviderHit.provider : null
    readonly property bool streamPrivacyActive: Notifications.privacyBlurActive || StreamShield.active

    readonly property string activeMode: {
        if (queryText.startsWith("="))
            return "calc";
        if (queryText.startsWith(":"))
            return "actions";
        if (queryText.startsWith(">"))
            return "shell";
        if (/^(mj\s|yaku(\s|$))/i.test(queryText))
            return "yaku";
        if (Config.modules.clipboard && /^(c\s|clip(\s|$))/i.test(queryText))
            return "clipboard";
        if (Config.modules.timers && /^(t\s|timer(\s|$))/i.test(queryText))
            return "timer";
        if (Config.modules.emoji && /^(e\s|em(\s|$))/i.test(queryText))
            return "emoji";
        if (matchedProviderHit)
            return "provider";
        return "all";
    }

    readonly property string strippedQuery: {
        if (activeMode === "yaku")
            return queryText.replace(/^(mj|yaku)\s*/i, "").trim();
        if (activeMode === "clipboard")
            return queryText.replace(/^(c|clip)\s*/i, "").trim();
        if (activeMode === "timer")
            return queryText.replace(/^(t|timer)\s*/i, "").trim();
        if (activeMode === "emoji")
            return queryText.replace(/^(e|em)\s*/i, "").trim();
        if (activeMode === "provider")
            return matchedProviderHit ? matchedProviderHit.strippedQuery : "";
        if (activeMode !== "all")
            return queryText.slice(1).trim();
        return queryText.trim();
    }

    onActiveModeChanged: {
        if (shown && activeMode === "clipboard")
            Clipboard.refresh();
        else if (activeMode !== "clipboard")
            Clipboard.clearPreview();
    }

    onSelectedResultChanged: {
        if (shown && activeMode === "clipboard" && !streamPrivacyActive && selectedResult && selectedResult.kind === "clipboard" && selectedResult.clipEntry)
            Clipboard.requestPreview(selectedResult.clipEntry);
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
        const _provRev = launcherProviders.revision;
        const _clipRev = Clipboard.revision;
        const _timerRev = Timers.revision;
        const now = openTimestamp > 0 ? openTimestamp : Date.now();
        const mode = activeMode;
        const q = strippedQuery;
        const maxItems = Math.max(1, Config.launcher.maxResults);
        const list = [];

        // 0. Active config-driven provider (prefix match)
        if (mode === "provider" && activeProvider) {
            return launcherProviders.itemsForProvider(
                activeProvider,
                q,
                now,
                maxItems,
                scoreMatch,
                streamPrivacyActive
            );
        }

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

        // 2b-clip. Clipboard History (c / clip prefix)
        if (mode === "clipboard") {
            if (!Clipboard.available && Clipboard.checked)
                return list;

            const lowQ = q.toLowerCase();
            if (lowQ === "clear" || lowQ === "wipe") {
                list.push({
                    kind: "clipboard-wipe",
                    id: "clip-wipe-all",
                    title: "Clear All Clipboard History",
                    subtitle: "Permanently wipe " + Clipboard.entries.length + " saved clipboard entries",
                    icon: "",
                    glyph: "󰆴",
                    accentColor: Theme.red,
                    destructive: true,
                    score: 10000,
                    frecency: 0
                });
            } else if (lowQ === "pause" || lowQ === "resume") {
                list.push({
                    kind: "clipboard-pause",
                    id: "clip-pause-toggle",
                    title: Clipboard.manualPaused ? "Resume Clipboard Recording" : "Pause Clipboard Recording",
                    subtitle: Clipboard.privacyPaused
                        ? "Recording is currently paused"
                        : "Stop storing newly copied items until resumed",
                    icon: "",
                    glyph: Clipboard.manualPaused ? "󰐊" : "󰏤",
                    accentColor: Theme.yellow,
                    destructive: false,
                    score: 10000,
                    frecency: 0
                });
            }

            const entries = Clipboard.entries;
            for (let ci = 0; ci < entries.length && list.length < maxItems; ci++) {
                const e = entries[ci];
                if (q.length > 0 && !e.text.toLowerCase().includes(lowQ))
                    continue;
                const hidden = streamPrivacyActive;
                const previewObj = hidden
                    ? {
                        isPrivate: true,
                        title: e.isImage ? "Image (Hidden)" : "Clipboard Entry (Hidden)",
                        subtitle: "Preview hidden while streaming privacy is active",
                        badge: "PRIVATE",
                        tags: [],
                        body: "Press Enter to copy · Ctrl+D to delete",
                        imageSource: ""
                    }
                    : {
                        isPrivate: false,
                        title: e.isImage ? "Clipboard Image" : "Clipboard Text",
                        subtitle: e.isImage ? e.imageMeta : ("Entry #" + e.id + " · Enter to copy · Ctrl+D to delete"),
                        badge: e.isImage ? e.imageFormat.toUpperCase() : "TEXT",
                        tags: Clipboard.privacyPaused ? ["Recording Paused"] : [],
                        body: e.isImage ? "" : e.text,
                        imageSource: ""
                    };
                list.push({
                    kind: "clipboard",
                    id: "clip-" + e.id,
                    title: hidden ? (e.isImage ? "Image entry (hidden)" : "Text entry (hidden)") : e.text,
                    subtitle: e.isImage ? ("Image · " + e.imageMeta) : ("Enter to copy · Ctrl+D to delete"),
                    icon: "",
                    glyph: e.isImage ? "󰋩" : "󰅌",
                    accentColor: e.isImage ? Theme.blue : Theme.accent,
                    destructive: false,
                    badge: e.isImage ? "IMG" : "",
                    clipEntry: e,
                    preview: previewObj,
                    score: 1000 - ci,
                    frecency: 0
                });
            }
            return list;
        }

        // 2b-timer. Timers (t / timer prefix)
        if (mode === "timer") {
            const parsed = Timers.parseInput(q);
            if (parsed) {
                const durStr = Timers.formatShortDuration(parsed.seconds);
                list.push({
                    kind: "timer-start",
                    id: "timer-start-" + parsed.seconds + "-" + parsed.label,
                    title: "Start " + durStr + " timer" + (parsed.label ? (" · " + parsed.label) : ""),
                    subtitle: "Enter to start countdown in bar",
                    icon: "",
                    glyph: "󱎫",
                    accentColor: Theme.green,
                    destructive: false,
                    timerSeconds: parsed.seconds,
                    timerLabel: parsed.label,
                    score: 10000,
                    frecency: 0
                });
            }

            // Active timers
            const active = Timers.timers;
            for (let ti = 0; ti < active.length; ti++) {
                const t = active[ti];
                const remStr = t.finished ? "Done!" : Timers.formatRemaining(t.remainingSeconds);
                list.push({
                    kind: "timer-item",
                    id: "timer-active-" + t.id,
                    title: (t.label ? (t.label + " · ") : "Timer · ") + remStr,
                    subtitle: t.finished
                        ? "Finished · Enter to dismiss"
                        : (t.paused ? "Paused · Enter to resume · Ctrl+D to cancel" : "Running · Enter to pause · Ctrl+D to cancel"),
                    icon: "",
                    glyph: t.paused ? "󰏤" : "󱎫",
                    accentColor: t.finished ? Theme.green : (t.paused ? Theme.muted : Theme.yellow),
                    destructive: false,
                    badge: t.finished ? "DONE" : (t.paused ? "PAUSED" : "LIVE"),
                    timerId: t.id,
                    score: 9000 - ti,
                    frecency: 0
                });
            }

            if (active.length > 1 && (q.length === 0 || "clear cancel stop".includes(q.toLowerCase()))) {
                list.push({
                    kind: "timer-cancel-all",
                    id: "timer-cancel-all",
                    title: "Cancel All Timers",
                    subtitle: "Stop all " + active.length + " active timers",
                    icon: "",
                    glyph: "󰅖",
                    accentColor: Theme.red,
                    destructive: false,
                    score: 8000,
                    frecency: 0
                });
            }

            // Quick presets when no custom duration typed
            if (!parsed) {
                const presets = [
                    { sec: 300, label: "", title: "5m Timer", sub: "Quick 5-minute countdown" },
                    { sec: 600, label: "", title: "10m Timer", sub: "10-minute countdown" },
                    { sec: 900, label: "", title: "15m Timer", sub: "15-minute countdown" },
                    { sec: 1500, label: "Pomodoro", title: "25m Pomodoro", sub: "25-minute focus session" }
                ];
                for (let pi = 0; pi < presets.length && list.length < maxItems; pi++) {
                    const p = presets[pi];
                    if (q.length > 0 && !p.title.toLowerCase().includes(q.toLowerCase()))
                        continue;
                    list.push({
                        kind: "timer-start",
                        id: "timer-preset-" + p.sec,
                        title: p.title,
                        subtitle: p.sub,
                        icon: "",
                        glyph: "󱎫",
                        accentColor: Theme.accent,
                        destructive: false,
                        timerSeconds: p.sec,
                        timerLabel: p.label,
                        score: 500 - pi,
                        frecency: 0
                    });
                }
            }
            return list.slice(0, maxItems);
        }

        // 2b-emoji. Emoji & Nerd Font Picker (e / em prefix)
        if (mode === "emoji") {
            const hits = EmojiData.search(q, 48);
            for (let ei = 0; ei < hits.length; ei++) {
                const em = hits[ei];
                const eid = "emoji-" + em.ch;
                const frec = LauncherHistory.scoreFor(eid, now);
                list.push({
                    kind: "emoji",
                    id: eid,
                    title: em.name,
                    subtitle: em.aliases + "  ·  Enter to copy",
                    icon: "",
                    glyph: em.ch,
                    accentColor: em.cat === "Nerd Font" ? Theme.blue : Theme.yellow,
                    destructive: false,
                    badge: em.cat === "Nerd Font" ? "NERD" : "EMOJI",
                    copyValue: em.ch,
                    score: (q.length === 0 ? 100 : (1000 - ei * 5)) + LauncherHistory.boostForScore(frec),
                    frecency: frec
                });
            }
            if (q.length === 0)
                list.sort((a, b) => b.frecency - a.frecency || b.score - a.score);
            return list.slice(0, Math.max(maxItems, 12));
        }

        // 2c. Unified Mahjong lookup for distinctive terms (no prefix needed)
        if (mode === "all" && q.length >= 3) {
            const uHits = Riichi.search(q, false, 4);
            for (let ui = 0; ui < uHits.length; ui++)
                list.push(makeYakuResult(uHits[ui]));
        }

        // 2d. Unified custom providers (includeInUnified: true)
        if (mode === "all" && q.length > 0) {
            const provHits = launcherProviders.unifiedItems(q, now, scoreMatch, streamPrivacyActive);
            for (let pi = 0; pi < provHits.length; pi++)
                list.push(provHits[pi]);
        }

        // 3. Built-in Actions (: prefix or unified search)
        if (mode === "actions" || (mode === "all" && q.length > 0)) {
            const builtIns = launcherActions.items;
            for (let i = 0; i < builtIns.length; i++) {
                const act = builtIns[i];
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
        if (shown)
            launcherProviders.onQueryUpdated(queryText);
    }

    onResultsChanged: {
        if (results.length === 0)
            selectedIndex = 0;
        else if (selectedIndex >= results.length)
            selectedIndex = results.length - 1;
    }

    onSelectedIndexChanged: {
        Qt.callLater(() => {
            if (!resultsFlick || !resultsRepeater || selectedIndex < 0 || selectedIndex >= resultsRepeater.count)
                return;
            const item = resultsRepeater.itemAt(selectedIndex);
            if (!item)
                return;
            const maxScroll = Math.max(0, resultsFlick.contentHeight - resultsFlick.height);
            if (maxScroll <= 0) {
                resultsFlick.contentY = 0;
                return;
            }
            const top = item.y;
            const bottom = item.y + item.height;
            if (top < resultsFlick.contentY)
                resultsFlick.contentY = Math.max(0, top);
            else if (bottom > resultsFlick.contentY + resultsFlick.height)
                resultsFlick.contentY = Math.min(maxScroll, bottom - resultsFlick.height);
        });
    }

    function setQuery(nextText) {
        const clean = String(nextText || "");
        cancelConfirm();
        searchInput.text = clean;
        searchInput.cursorPosition = clean.length;
        searchInput.forceActiveFocus();
    }

    function close() {
        cancelConfirm();
        Clipboard.clearPreview();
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

    function runItem(item) {
        launcherActions.execute(item, {
            close: () => root.close(),
            setQuery: next => root.setQuery(next),
            refreshProvider: pid => launcherProviders.refreshProvider(pid, root.queryText)
        });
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
        width: Math.min(parent.width - Math.round(32 * root.uiScale), Math.round(Config.launcher.width * root.uiScale))
        height: Math.min(parent.height - Math.round(48 * root.uiScale), cardColumn.implicitHeight + Math.round(24 * root.uiScale))
        color: Theme.bg
        radius: Math.round((Theme.radius + 4) * root.uiScale)
        border.width: 1
        border.color: root.pendingAction ? root.pendingAction.accentColor : Theme.muted
        clip: true

        readonly property int previewReserve: (yakuPreview.visible ? (yakuPreview.implicitHeight + Math.round(8 * root.uiScale)) : 0)
            + (detailPreview.visible ? (detailPreview.implicitHeight + Math.round(8 * root.uiScale)) : 0)
        readonly property int maxResultsHeight: Math.max(
            Math.round(130 * root.uiScale),
            parent.height - Math.round(170 * root.uiScale) - previewReserve
        )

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
                            if (root.activeMode === "clipboard")
                                return "󰅌";
                            if (root.activeMode === "timer")
                                return "󱎫";
                            if (root.activeMode === "emoji")
                                return "󰞅";
                            if (root.activeMode === "provider" && root.activeProvider)
                                return root.activeProvider.glyph;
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
                            if (root.activeMode === "clipboard")
                                return Theme.accent;
                            if (root.activeMode === "timer")
                                return Theme.green;
                            if (root.activeMode === "emoji")
                                return Theme.yellow;
                            if (root.activeMode === "provider" && root.activeProvider)
                                return root.activeProvider.accentColor;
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
                            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_R) {
                                if (root.activeMode === "provider" && root.activeProvider && root.activeProvider.type === "command") {
                                    launcherProviders.refreshProvider(root.activeProvider.id, root.queryText);
                                    event.accepted = true;
                                } else if (root.activeMode === "clipboard") {
                                    Clipboard.refresh();
                                    event.accepted = true;
                                }
                            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_D) {
                                if (root.activeMode === "clipboard" && root.selectedResult && root.selectedResult.kind === "clipboard") {
                                    Clipboard.deleteEntry(root.selectedResult.clipEntry);
                                    event.accepted = true;
                                } else if (root.activeMode === "timer" && root.selectedResult && root.selectedResult.kind === "timer-item") {
                                    Timers.cancel(root.selectedResult.timerId);
                                    event.accepted = true;
                                }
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
                                const _rev = launcherProviders.revision;
                                if (root.activeMode === "calc")
                                    return "CALC";
                                if (root.activeMode === "actions")
                                    return "CMD";
                                if (root.activeMode === "yaku")
                                    return "YAKU";
                                if (root.activeMode === "clipboard")
                                    return Clipboard.privacyPaused ? "CLIP · PAUSED" : "CLIP";
                                if (root.activeMode === "timer")
                                    return "TIMER";
                                if (root.activeMode === "emoji")
                                    return "EMOJI";
                                if (root.activeMode === "provider" && root.activeProvider) {
                                    const loading = launcherProviders.isProviderLoading(root.activeProvider.id);
                                    return root.activeProvider.badge + (loading ? " …" : "");
                                }
                                return "RUN";
                            }
                            color: {
                                if (root.activeMode === "calc" || root.activeMode === "yaku" || root.activeMode === "timer")
                                    return Theme.green;
                                if (root.activeMode === "actions" || root.activeMode === "emoji")
                                    return Theme.yellow;
                                if (root.activeMode === "clipboard")
                                    return Clipboard.privacyPaused ? Theme.yellow : Theme.accent;
                                if (root.activeMode === "provider" && root.activeProvider)
                                    return root.activeProvider.accentColor;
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

            // Results list (scrolls cleanly on compact 768px displays)
            Flickable {
                id: resultsFlick
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(resultsCol.implicitHeight, card.maxResultsHeight)
                contentWidth: width
                contentHeight: resultsCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height

                ColumnLayout {
                    id: resultsCol
                    width: resultsFlick.width
                    spacing: Math.round(3 * root.uiScale)

                    Repeater {
                        id: resultsRepeater
                        model: root.results

                        LauncherResultRow {
                            required property var modelData
                            required property int index

                            item: modelData
                            isSelected: index === root.selectedIndex
                            uiScale: root.uiScale

                            onActivated: {
                                root.selectedIndex = index;
                                root.activateItem(modelData);
                            }
                        }
                    }

                    Text {
                        readonly property string providerErr: (root.activeMode === "provider" && root.activeProvider)
                            ? launcherProviders.providerError(root.activeProvider.id)
                            : ""
                        readonly property bool providerLoading: (root.activeMode === "provider" && root.activeProvider)
                            ? launcherProviders.isProviderLoading(root.activeProvider.id)
                            : false

                        visible: root.results.length === 0
                        Layout.fillWidth: true
                        Layout.topMargin: Math.round(12 * root.uiScale)
                        Layout.bottomMargin: Math.round(12 * root.uiScale)
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: {
                            const _rev = launcherProviders.revision;
                            if (root.activeMode === "calc")
                                return "Type an expression, e.g. 2+2*5 or sqrt(144)";
                            if (root.activeMode === "shell")
                                return "Type a shell command to run";
                            if (root.activeMode === "yaku")
                                return "Try: flush, 2 han open, yakuman, furiten, or 3 han 40 fu";
                            if (root.activeMode === "clipboard") {
                                if (Clipboard.loading)
                                    return "Loading clipboard history…";
                                if (Clipboard.checked && !Clipboard.available)
                                    return "cliphist not installed (enable programs.bowerbird.features.clipboard)";
                                return root.strippedQuery.length > 0 ? "No matching clipboard entries" : "Clipboard history is empty";
                            }
                            if (root.activeMode === "timer")
                                return "Type a duration, e.g. 15m pasta, 25m, 1h30m, or 90s";
                            if (root.activeMode === "emoji")
                                return "Try: fire, check, wifi, nix, coffee, or nerd";
                            if (root.activeMode === "provider" && root.activeProvider) {
                                if (providerErr)
                                    return "Provider error: " + providerErr;
                                if (providerLoading)
                                    return "Loading " + root.activeProvider.badge.toLowerCase() + "...";
                                if (root.activeProvider.minQueryLength > 0 && root.strippedQuery.length < root.activeProvider.minQueryLength)
                                    return root.activeProvider.placeholder;
                                if (root.strippedQuery.length === 0)
                                    return root.activeProvider.placeholder;
                                return "No matches";
                            }
                            return "No matches";
                        }
                        color: providerErr ? Theme.red : Theme.muted
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        }
                    }
                }
            }

            // Rich detail + styled mini-tile preview card when a Riichi Mahjong item is selected
            LauncherYakuPreview {
                id: yakuPreview
                visible: root.selectedResult !== null
                    && root.selectedResult.kind === "yaku"
                    && root.pendingAction === null
                selectedItem: root.selectedResult
                uiScale: root.uiScale
            }

            // Generic detail preview card for custom providers and clipboard entries
            LauncherDetailPreview {
                id: detailPreview
                visible: root.selectedResult !== null
                    && (root.selectedResult.kind === "provider" || root.selectedResult.kind === "clipboard")
                    && !!root.selectedResult.preview
                    && root.pendingAction === null
                selectedItem: root.selectedResult
                uiScale: root.uiScale
            }

            // Armed destructive confirmation bar (blocks accidental double-Enter during cooldown)
            LauncherConfirmBar {
                visible: root.pendingAction !== null
                pendingAction: root.pendingAction
                confirmArmed: root.confirmArmed
                confirmProgress: root.confirmProgress
                uiScale: root.uiScale
                onConfirmed: root.runItem(root.pendingAction)
            }

            // Footer hints (hidden while confirmation banner is active)
            RowLayout {
                visible: root.pendingAction === null
                Layout.fillWidth: true
                Layout.topMargin: Math.round(2 * root.uiScale)
                Layout.leftMargin: Math.round(4 * root.uiScale)
                Layout.rightMargin: Math.round(4 * root.uiScale)

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: "= math  ·  : actions  ·  > shell"
                        + (Config.modules.clipboard ? "  ·  c clip" : "")
                        + (Config.modules.timers ? "  ·  t timer" : "")
                        + (Config.modules.emoji ? "  ·  e emoji" : "")
                        + "  ·  mj yaku"
                        + (launcherProviders.footerHintSegment ? ("  ·  " + launcherProviders.footerHintSegment) : "")
                    color: Theme.muted
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                    }
                }

                Text {
                    text: (root.activeMode === "provider" && root.activeProvider && root.activeProvider.type === "command"
                        ? "^r refresh  ·  "
                        : "")
                        + "↑↓ navigate  ·  ↵ run  ·  esc close"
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
