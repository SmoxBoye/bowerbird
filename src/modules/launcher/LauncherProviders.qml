import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services

Scope {
    id: root

    // Incremented whenever provider items, loading state, or errors change
    property int revision: 0

    // Map of providerId -> dynamic ProviderRunner instance
    property var _runners: ({})

    function resolveAccent(nameOrColor, fallback) {
        if (!nameOrColor)
            return fallback !== undefined ? fallback : Theme.accent;
        const raw = String(nameOrColor).trim();
        const lower = raw.toLowerCase();
        if (lower === "accent")
            return Theme.accent;
        if (lower === "blue")
            return Theme.blue;
        if (lower === "green")
            return Theme.green;
        if (lower === "yellow")
            return Theme.yellow;
        if (lower === "red")
            return Theme.red;
        if (lower === "fg")
            return Theme.fg;
        if (lower === "muted")
            return Theme.muted;
        if (raw.startsWith("#") || raw.startsWith("rgb"))
            return Qt.color(raw);
        return fallback !== undefined ? fallback : Theme.accent;
    }

    function expandTemplate(str, query) {
        if (str === undefined || str === null)
            return "";
        const q = String(query || "");
        const qUrl = encodeURIComponent(q);
        return String(str)
            .replace(/\{queryUrl\}/g, qUrl)
            .replace(/\{query\}/g, q);
    }

    function _inferType(raw) {
        const explicit = String(raw.type || "").trim().toLowerCase();
        if (explicit === "command" || explicit === "static" || explicit === "template")
            return explicit;
        if (raw.command !== undefined && raw.command !== null)
            return "command";
        if (Array.isArray(raw.items))
            return "static";
        if (raw.action !== undefined && raw.action !== null)
            return "template";
        return "static";
    }

    function _isShellArgv(argv) {
        if (!argv || argv.length < 2)
            return false;
        const bin = String(argv[0] || "").split("/").pop();
        return (bin === "sh" || bin === "bash" || bin === "zsh" || bin === "dash" || bin === "fish")
            && String(argv[1] || "") === "-c";
    }

    function _normalizeCommandSpec(cmd) {
        if (Array.isArray(cmd)) {
            const out = [];
            for (let i = 0; i < cmd.length; i++)
                out.push(String(cmd[i]));
            return out;
        }
        if (typeof cmd === "string" && cmd.trim().length > 0)
            return ["sh", "-c", cmd];
        return [];
    }

    readonly property var providers: {
        const rawList = Config.launcher.providers;
        const out = [];
        if (!rawList || !rawList.length)
            return out;

        const seenIds = {};
        for (let i = 0; i < rawList.length; i++) {
            const r = rawList[i];
            if (!r || typeof r !== "object")
                continue;
            if (r.enabled === false)
                continue;

            let id = String(r.id || ("provider-" + (i + 1))).trim();
            if (!id)
                id = "provider-" + (i + 1);
            if (seenIds[id])
                id = id + "-" + (i + 1);
            seenIds[id] = true;

            const type = _inferType(r);
            const prefix = r.prefix !== undefined && r.prefix !== null ? String(r.prefix) : "";
            const commandSpec = _normalizeCommandSpec(r.command);
            if (type === "command" && commandSpec.length === 0)
                continue;

            const fetchRaw = String(r.fetchMode || (type === "command" ? "onOpen" : "static")).toLowerCase();
            const fetchMode = (fetchRaw === "cached" || fetchRaw === "live" || fetchRaw === "onopen")
                ? (fetchRaw === "onopen" ? "onOpen" : fetchRaw)
                : "onOpen";

            const badge = String(r.badge || id.toUpperCase()).trim();
            const glyph = String(r.glyph || (type === "template" ? "󰖟" : "󰀻"));
            const accentColor = resolveAccent(r.accent, Theme.accent);

            out.push({
                id: id,
                type: type,
                prefix: prefix,
                prefixLower: prefix.toLowerCase(),
                badge: badge,
                glyph: glyph,
                accentColor: accentColor,
                placeholder: String(r.placeholder || ("Type to filter " + badge.toLowerCase() + "...")),
                command: commandSpec,
                fetchMode: fetchMode,
                cacheTtlMs: typeof r.cacheTtlMs === "number" ? Math.max(1000, r.cacheTtlMs) : 15000,
                debounceMs: typeof r.debounceMs === "number" ? Math.max(50, r.debounceMs) : 200,
                minQueryLength: typeof r.minQueryLength === "number" ? Math.max(0, Math.round(r.minQueryLength)) : 0,
                includeInUnified: !!r.includeInUnified,
                frecency: r.frecency !== false,
                redactWhenStreaming: !!r.redactWhenStreaming,
                items: Array.isArray(r.items) ? r.items : [],
                templateTitle: String(r.title || "{query}"),
                templateSubtitle: String(r.subtitle || ""),
                templateAction: r.action || null,
                keepOpen: !!r.keepOpen,
                refreshAfter: !!r.refreshAfter
            });
        }
        return out;
    }

    // Sorted longest-prefix-first for unambiguous prefix matching
    readonly property var _prefixSorted: {
        const list = [];
        for (let i = 0; i < providers.length; i++) {
            if (providers[i].prefix.length > 0)
                list.push(providers[i]);
        }
        list.sort((a, b) => b.prefix.length - a.prefix.length);
        return list;
    }

    // Compact footer summary of up to 3 configured prefix providers
    readonly property string footerHintSegment: {
        const parts = [];
        for (let i = 0; i < providers.length && parts.length < 3; i++) {
            const p = providers[i];
            if (!p.prefix)
                continue;
            const pTrim = p.prefix.trim();
            if (!pTrim)
                continue;
            parts.push(pTrim + " " + p.badge.toLowerCase());
        }
        return parts.join("  ·  ");
    }

    onProvidersChanged: _syncRunners()

    Component.onCompleted: _syncRunners()

    Component.onDestruction: {
        for (const id in _runners) {
            if (_runners[id])
                _runners[id].destroy();
        }
        _runners = ({});
    }

    Component {
        id: runnerComponent

        Scope {
            id: runner

            property var providerConfig: null
            property bool loading: false
            property string errorText: ""
            property var rawItems: []
            property double fetchedAt: 0
            property string lastQuery: ""
            property int _requestSeq: 0
            property string _pendingQuery: ""
            property var _activeProc: null

            Component.onDestruction: {
                debounceTimer.stop();
                _requestSeq++;
                if (_activeProc) {
                    _activeProc.running = false;
                    _activeProc.destroy();
                    _activeProc = null;
                }
            }

            Component {
                id: fetchProcComponent

                Process {
                    id: fetchProc
                    property int seq: 0
                    property bool exited: false
                    property int exitCode: 0
                    property bool outDone: false
                    property bool errDone: false
                    property bool finalized: false

                    function maybeFinish() {
                        if (finalized)
                            return;
                        if (exited && fetchProc.seq !== runner._requestSeq) {
                            finalized = true;
                            if (runner._activeProc === fetchProc)
                                runner._activeProc = null;
                            fetchProc.destroy();
                            return;
                        }
                        if (!exited || !outDone || !errDone)
                            return;
                        finalized = true;
                        if (runner._activeProc === fetchProc)
                            runner._activeProc = null;
                        runner.loading = false;
                        if (exitCode !== 0) {
                            const err = (errCollector.text || "").trim();
                            runner.errorText = err
                                ? err.split("\n")[0]
                                : ("Command exited with code " + exitCode);
                            root.revision++;
                            fetchProc.destroy();
                            return;
                        }
                        try {
                            runner.rawItems = runner._parseStdout(outCollector.text);
                            runner.fetchedAt = Date.now();
                            runner.errorText = "";
                        } catch (e) {
                            runner.errorText = "Invalid JSON from provider";
                        }
                        root.revision++;
                        fetchProc.destroy();
                    }

                    stdout: StdioCollector {
                        id: outCollector
                        waitForEnd: true
                        onStreamFinished: {
                            fetchProc.outDone = true;
                            fetchProc.maybeFinish();
                        }
                    }

                    stderr: StdioCollector {
                        id: errCollector
                        waitForEnd: true
                        onStreamFinished: {
                            fetchProc.errDone = true;
                            fetchProc.maybeFinish();
                        }
                    }

                    onExited: code => {
                        fetchProc.exitCode = code;
                        fetchProc.exited = true;
                        fetchProc.maybeFinish();
                    }
                }
            }

            function _cancelActive() {
                _requestSeq++;
                if (_activeProc) {
                    const old = _activeProc;
                    _activeProc = null;
                    old.running = false;
                }
            }

            function _buildArgv(query) {
                const p = providerConfig;
                if (!p || !p.command || p.command.length === 0)
                    return [];
                // Never expand {query} directly into `sh -c` strings (shell injection risk);
                // shell providers should read "$BOWERBIRD_QUERY" from the environment instead.
                const isShell = root._isShellArgv(p.command);
                const expanded = [];
                for (let i = 0; i < p.command.length; i++)
                    expanded.push(isShell ? p.command[i] : root.expandTemplate(p.command[i], query));
                return [
                    "env",
                    "BOWERBIRD_QUERY=" + String(query || ""),
                    "BOWERBIRD_PROVIDER_ID=" + p.id,
                    "--"
                ].concat(expanded);
            }

            function fetchNow(query) {
                const p = providerConfig;
                if (!p || p.type !== "command")
                    return;

                debounceTimer.stop();
                const q = String(query || "");
                const argv = _buildArgv(q);
                if (argv.length === 0)
                    return;

                _cancelActive();
                const seq = _requestSeq;
                lastQuery = q;
                loading = true;
                errorText = "";

                const procObj = fetchProcComponent.createObject(runner, {
                    seq: seq,
                    command: argv
                });
                if (!procObj) {
                    loading = false;
                    errorText = "Failed to spawn provider process";
                    root.revision++;
                    return;
                }
                _activeProc = procObj;
                procObj.running = true;
                root.revision++;
            }

            function scheduleLiveFetch(query) {
                const p = providerConfig;
                if (!p || p.type !== "command")
                    return;
                const q = String(query || "");
                if (q.length < p.minQueryLength) {
                    debounceTimer.stop();
                    _cancelActive();
                    loading = false;
                    errorText = "";
                    rawItems = [];
                    lastQuery = q;
                    root.revision++;
                    return;
                }
                if (q === lastQuery && (loading || fetchedAt > 0))
                    return;
                _pendingQuery = q;
                debounceTimer.interval = p.debounceMs;
                debounceTimer.restart();
            }

            function invalidate() {
                fetchedAt = 0;
                lastQuery = "";
            }

            function _parseStdout(text) {
                const trimmed = (text || "").trim();
                if (!trimmed)
                    return [];
                const parsed = JSON.parse(trimmed);
                if (Array.isArray(parsed))
                    return parsed;
                if (parsed && typeof parsed === "object" && Array.isArray(parsed.items))
                    return parsed.items;
                return [];
            }

            Timer {
                id: debounceTimer
                repeat: false
                onTriggered: runner.fetchNow(runner._pendingQuery)
            }
        }
    }

    function _syncRunners() {
        const next = {};
        const wanted = {};
        for (let i = 0; i < providers.length; i++) {
            const p = providers[i];
            if (p.type !== "command")
                continue;
            wanted[p.id] = p;
            if (_runners[p.id]) {
                _runners[p.id].providerConfig = p;
                next[p.id] = _runners[p.id];
            } else {
                const obj = runnerComponent.createObject(root, { providerConfig: p });
                if (obj)
                    next[p.id] = obj;
            }
        }
        for (const oldId in _runners) {
            if (!wanted[oldId] && _runners[oldId])
                _runners[oldId].destroy();
        }
        _runners = next;
        revision++;
    }

    function providerById(id) {
        if (!id)
            return null;
        for (let i = 0; i < providers.length; i++) {
            if (providers[i].id === id)
                return providers[i];
        }
        return null;
    }

    function matchPrefix(queryText) {
        if (!queryText)
            return null;
        const lower = queryText.toLowerCase();
        const list = _prefixSorted;
        for (let i = 0; i < list.length; i++) {
            const p = list[i];
            if (lower.startsWith(p.prefixLower)) {
                return {
                    provider: p,
                    strippedQuery: queryText.slice(p.prefix.length).trim()
                };
            }
        }
        return null;
    }

    function _ensureFetched(provider, strippedQuery, forceRefresh) {
        if (!provider || provider.type !== "command")
            return;
        const runner = _runners[provider.id];
        if (!runner)
            return;

        if (provider.fetchMode === "live") {
            if (forceRefresh)
                runner.fetchNow(strippedQuery);
            else
                runner.scheduleLiveFetch(strippedQuery);
            return;
        }

        if (forceRefresh) {
            runner.fetchNow("");
            return;
        }

        const now = Date.now();
        if (provider.fetchMode === "cached") {
            if (runner.fetchedAt === 0 || (now - runner.fetchedAt) >= provider.cacheTtlMs)
                runner.fetchNow("");
            return;
        }

        // onOpen
        if (runner.fetchedAt === 0 && !runner.loading)
            runner.fetchNow("");
    }

    function onLauncherOpened() {
        for (let i = 0; i < providers.length; i++) {
            const p = providers[i];
            if (p.type !== "command")
                continue;
            const runner = _runners[p.id];
            if (!runner)
                continue;
            if (p.fetchMode === "onOpen") {
                runner.invalidate();
                if (p.includeInUnified)
                    runner.fetchNow("");
            } else if (p.fetchMode === "cached" && p.includeInUnified) {
                _ensureFetched(p, "", false);
            }
        }
    }

    function onQueryUpdated(queryText) {
        const hit = matchPrefix(queryText);
        if (!hit)
            return;
        _ensureFetched(hit.provider, hit.strippedQuery, false);
    }

    function refreshProvider(providerId, currentQueryText) {
        const p = providerById(providerId);
        if (!p || p.type !== "command")
            return;
        const runner = _runners[p.id];
        if (!runner)
            return;
        runner.invalidate();
        let stripped = "";
        if (currentQueryText) {
            const hit = matchPrefix(currentQueryText);
            if (hit && hit.provider.id === p.id)
                stripped = hit.strippedQuery;
        }
        _ensureFetched(p, stripped, true);
    }

    function isProviderLoading(providerId) {
        const _rev = revision;
        const runner = _runners[providerId];
        return !!(runner && runner.loading);
    }

    function providerError(providerId) {
        const _rev = revision;
        const runner = _runners[providerId];
        return runner ? runner.errorText : "";
    }

    function _normalizeAction(rawItem, query, allowTemplateExpand) {
        let act = rawItem.action;
        if (!act || typeof act !== "object") {
            if (rawItem.copyValue !== undefined)
                act = { type: "copy", text: String(rawItem.copyValue) };
            else if (rawItem.url !== undefined)
                act = { type: "open", url: String(rawItem.url) };
            else if (rawItem.command !== undefined)
                act = { type: "exec", command: rawItem.command };
            else if (rawItem.query !== undefined)
                act = { type: "query", text: String(rawItem.query) };
            else if (rawItem.actionId !== undefined)
                act = { type: "action", actionId: String(rawItem.actionId) };
            else
                return null;
        }

        const expand = str => allowTemplateExpand ? expandTemplate(str, query) : String(str !== undefined && str !== null ? str : "");
        const type = String(act.type || "exec").toLowerCase();
        if (type === "copy") {
            return {
                type: "copy",
                text: expand(act.text !== undefined ? act.text : rawItem.title)
            };
        }
        if (type === "open") {
            return {
                type: "open",
                url: expand(act.url !== undefined ? act.url : (act.target || ""))
            };
        }
        if (type === "query") {
            return {
                type: "query",
                text: expand(act.text !== undefined ? act.text : "")
            };
        }
        if (type === "action" || type === "ipc") {
            return {
                type: "action",
                actionId: String(act.actionId || act.id || "")
            };
        }
        // Default: exec (never expand {query} into shell strings or dynamic command-provider output)
        const spec = _normalizeCommandSpec(act.command);
        const expandArgs = allowTemplateExpand && !_isShellArgv(spec);
        const expanded = [];
        for (let i = 0; i < spec.length; i++)
            expanded.push(expandArgs ? expandTemplate(spec[i], query) : spec[i]);
        return {
            type: "exec",
            command: expanded,
            workingDir: act.workingDir ? expand(act.workingDir) : ""
        };
    }

    function _normalizePreview(rawPreview, title, badge, redacted) {
        if (!rawPreview)
            return null;
        if (redacted) {
            return {
                title: "Hidden while streaming",
                subtitle: "Privacy mode active",
                badge: "REDACTED",
                tags: [],
                body: "Preview content is masked while screen sharing or Stream Shield is active."
            };
        }
        if (typeof rawPreview === "string") {
            return {
                title: title,
                subtitle: "",
                badge: badge,
                tags: [],
                body: rawPreview
            };
        }
        if (typeof rawPreview !== "object")
            return null;
        const tags = [];
        if (Array.isArray(rawPreview.tags)) {
            for (let i = 0; i < rawPreview.tags.length; i++) {
                const t = String(rawPreview.tags[i] || "").trim();
                if (t)
                    tags.push(t);
            }
        }
        return {
            title: String(rawPreview.title || title || ""),
            subtitle: String(rawPreview.subtitle || ""),
            badge: String(rawPreview.badge || badge || ""),
            tags: tags,
            body: String(rawPreview.body || rawPreview.details || "")
        };
    }

    function _resolveIcon(rawIcon) {
        if (!rawIcon)
            return "";
        const s = String(rawIcon).trim();
        if (!s)
            return "";
        if (s.startsWith("/") || s.startsWith("file://") || s.startsWith("image://"))
            return s;
        return Quickshell.iconPath(s, true) || "";
    }

    function _buildResultItem(provider, rawItem, index, score, frecency, query, redactActive) {
        const allowTemplate = provider.type !== "command";
        const rawTitle = allowTemplate ? expandTemplate(rawItem.title || "", query) : String(rawItem.title || "");
        const rawSubtitle = allowTemplate ? expandTemplate(rawItem.subtitle || "", query) : String(rawItem.subtitle || "");
        const rawBadge = rawItem.badge !== undefined && rawItem.badge !== null
            ? (allowTemplate ? expandTemplate(rawItem.badge, query) : String(rawItem.badge))
            : "";
        const itemId = String(rawItem.id || (rawTitle + "-" + index));
        const fullId = "provider:" + provider.id + ":" + itemId;
        const accentColor = resolveAccent(rawItem.accent, provider.accentColor);
        const shouldRedact = !!(redactActive && (provider.redactWhenStreaming || rawItem.redact));

        const title = shouldRedact
            ? String(rawItem.redactedTitle || "••••••••  (hidden while streaming)")
            : rawTitle;
        const subtitle = shouldRedact
            ? (provider.badge + " · redacted while streaming")
            : rawSubtitle;
        const badge = shouldRedact ? "HIDDEN" : rawBadge;
        const action = _normalizeAction(rawItem, query, allowTemplate);
        const preview = _normalizePreview(rawItem.preview, rawTitle, rawBadge, shouldRedact);

        return {
            kind: "provider",
            id: fullId,
            providerId: provider.id,
            title: title,
            subtitle: subtitle,
            icon: shouldRedact ? "" : _resolveIcon(rawItem.icon),
            glyph: shouldRedact ? "󰗹" : String(rawItem.glyph || provider.glyph),
            accentColor: shouldRedact ? Theme.red : accentColor,
            destructive: !!rawItem.destructive,
            badge: badge,
            redacted: shouldRedact,
            frecencyEnabled: provider.frecency,
            keepOpen: rawItem.keepOpen !== undefined ? !!rawItem.keepOpen : provider.keepOpen,
            refreshAfter: rawItem.refreshAfter !== undefined ? !!rawItem.refreshAfter : provider.refreshAfter,
            providerAction: action,
            actionType: action ? action.type : "exec",
            preview: preview,
            score: score,
            frecency: frecency
        };
    }

    function _rawItemsFor(provider, strippedQuery) {
        if (!provider)
            return [];
        if (provider.type === "static")
            return provider.items;
        if (provider.type === "template") {
            if (strippedQuery.length < provider.minQueryLength)
                return [];
            return [{
                id: "template",
                title: provider.templateTitle,
                subtitle: provider.templateSubtitle,
                badge: provider.badge,
                action: provider.templateAction
            }];
        }
        const runner = _runners[provider.id];
        return runner ? runner.rawItems : [];
    }

    function itemsForProvider(provider, strippedQuery, nowMs, maxItems, scoreFn, redactActive) {
        const _rev = revision;
        if (!provider)
            return [];

        const rawItems = _rawItemsFor(provider, strippedQuery);
        const list = [];
        const isLive = provider.type === "command" && provider.fetchMode === "live";

        for (let i = 0; i < rawItems.length; i++) {
            const raw = rawItems[i];
            if (!raw || typeof raw !== "object" || !raw.title)
                continue;

            const fullId = "provider:" + provider.id + ":" + String(raw.id || (raw.title + "-" + i));
            const frecency = provider.frecency ? LauncherHistory.scoreFor(fullId, nowMs) : 0;

            let sc = 0;
            if (provider.type === "template") {
                sc = 10000;
            } else if (isLive) {
                sc = typeof raw.score === "number" ? raw.score : (1000 - i);
            } else if (strippedQuery.length === 0) {
                sc = (typeof raw.score === "number" ? raw.score : (500 - i))
                    + LauncherHistory.boostForScore(frecency);
            } else {
                const secondary = String(raw.keywords || "") + " " + String(raw.subtitle || "") + " " + String(raw.badge || "");
                const match = scoreFn(strippedQuery, String(raw.title), secondary);
                if (match <= 0)
                    continue;
                sc = match + LauncherHistory.boostForScore(frecency);
            }

            list.push(_buildResultItem(provider, raw, i, sc, frecency, strippedQuery, redactActive));
        }

        if (!isLive && provider.type !== "template") {
            if (strippedQuery.length === 0)
                list.sort((a, b) => b.frecency - a.frecency || b.score - a.score || a.title.localeCompare(b.title));
            else
                list.sort((a, b) => b.score - a.score || b.frecency - a.frecency || a.title.localeCompare(b.title));
        }

        return list.slice(0, maxItems);
    }

    function unifiedItems(queryText, nowMs, scoreFn, redactActive) {
        const _rev = revision;
        const out = [];
        if (!queryText || queryText.length === 0)
            return out;

        for (let i = 0; i < providers.length; i++) {
            const p = providers[i];
            if (!p.includeInUnified || p.type === "template")
                continue;
            if (p.type === "command" && p.fetchMode === "live")
                continue;

            const rawItems = _rawItemsFor(p, queryText);
            for (let j = 0; j < rawItems.length; j++) {
                const raw = rawItems[j];
                if (!raw || typeof raw !== "object" || !raw.title)
                    continue;
                const secondary = String(raw.keywords || "") + " " + String(raw.subtitle || "") + " " + p.badge;
                const match = scoreFn(queryText, String(raw.title), secondary);
                if (match <= 0)
                    continue;

                const fullId = "provider:" + p.id + ":" + String(raw.id || (raw.title + "-" + j));
                const frecency = p.frecency ? LauncherHistory.scoreFor(fullId, nowMs) : 0;
                const sc = match + LauncherHistory.boostForScore(frecency);
                out.push(_buildResultItem(p, raw, j, sc, frecency, queryText, redactActive));
            }
        }
        return out;
    }
}
