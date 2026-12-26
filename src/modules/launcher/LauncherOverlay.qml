import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import "Calculator.js" as Calc
import "RiichiYaku.js" as Riichi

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
        searchInput.text = "";
        queryText = "";
        selectedIndex = 0;
        resultsFlick.contentY = 0;
        cancelConfirm();
        launcherProviders.onLauncherOpened();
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
        if (matchedProviderHit)
            return "provider";
        return "all";
    }

    readonly property string strippedQuery: {
        if (activeMode === "yaku")
            return queryText.replace(/^(mj|yaku)\s*/i, "").trim();
        if (activeMode === "provider")
            return matchedProviderHit ? matchedProviderHit.strippedQuery : "";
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

        readonly property int maxResultsHeight: Math.max(
            Math.round(160 * root.uiScale),
            parent.height - Math.round(250 * root.uiScale)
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
                                if (root.activeMode === "provider" && root.activeProvider) {
                                    const loading = launcherProviders.isProviderLoading(root.activeProvider.id);
                                    return root.activeProvider.badge + (loading ? " …" : "");
                                }
                                return "RUN";
                            }
                            color: {
                                if (root.activeMode === "calc" || root.activeMode === "yaku")
                                    return Theme.green;
                                if (root.activeMode === "actions")
                                    return Theme.yellow;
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
                visible: root.selectedResult !== null
                    && root.selectedResult.kind === "yaku"
                    && root.pendingAction === null
                selectedItem: root.selectedResult
                uiScale: root.uiScale
            }

            // Generic detail preview card when a custom provider item defines preview metadata
            LauncherDetailPreview {
                visible: root.selectedResult !== null
                    && root.selectedResult.kind === "provider"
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
                    text: "= math  ·  : actions  ·  > shell  ·  mj yaku"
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
