pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

Singleton {
    id: root

    readonly property double dayInMs: 86400000
    readonly property real maxFrecencyBonus: 150
    readonly property real frecencyHalfPoint: 1.5

    readonly property string stateDir: {
        const override = Quickshell.env("BOWERBIRD_STATE_DIR");
        if (override && override.length > 0)
            return override;
        const xdg = Quickshell.env("XDG_STATE_HOME");
        if (xdg && xdg.length > 0)
            return xdg + "/bowerbird";
        const home = Quickshell.env("HOME");
        return (home && home.length > 0) ? (home + "/.local/state/bowerbird") : "";
    }

    readonly property string historyPath: stateDir ? (stateDir + "/launcher-history.json") : ""

    // Incremented whenever history loads or updates so QML bindings recompute.
    property int revision: 0

    // Map of itemId -> array of Unix ms timestamps (oldest to newest).
    property var _items: ({})
    property bool _loaded: false
    property bool _dirReady: false
    property bool _pendingSave: false

    function _maxHistoryPerItem() {
        return Math.max(1, Config.launcher.maxHistoryPerItem);
    }

    function _maxTrackedItems() {
        return Math.max(1, Config.launcher.maxTrackedItems);
    }

    function _halfLifeDays() {
        return Math.max(0.05, Config.launcher.frecencyHalfLifeDays);
    }

    // Frequency-based time-decay score (ported from myna):
    // Each past launch contributes 1 / (daysSince / halfLifeDays + 1).
    function _computeScore(uses, nowMs) {
        if (!uses || uses.length === 0)
            return 0;
        const now = nowMs !== undefined ? nowMs : Date.now();
        const halfLife = _halfLifeDays();
        let sum = 0;
        for (let i = 0; i < uses.length; i++) {
            const ts = uses[i];
            if (typeof ts !== "number" || !isFinite(ts))
                continue;
            const daysSince = Math.max(0, (now - ts) / dayInMs);
            sum += 1.0 / (daysSince / halfLife + 1.0);
        }
        return sum;
    }

    function scoreFor(itemId, nowMs) {
        if (!itemId)
            return 0;
        return _computeScore(_items[itemId], nowMs);
    }

    // Map unbounded raw frecency into a bounded score boost [0, maxFrecencyBonus)
    // so frequently used items win within a match tier without letting weak
    // substring/fuzzy hits override exact or prefix matches.
    function boostForScore(rawScore) {
        if (!rawScore || rawScore <= 0)
            return 0;
        return maxFrecencyBonus * (rawScore / (rawScore + frecencyHalfPoint));
    }

    function boostFor(itemId, nowMs) {
        return boostForScore(scoreFor(itemId, nowMs));
    }

    function recordUse(itemId) {
        if (!itemId || typeof itemId !== "string")
            return;

        const now = Date.now();
        const maxPerItem = _maxHistoryPerItem();
        const maxItems = _maxTrackedItems();

        const next = {};
        const existingKeys = Object.keys(_items);
        for (let i = 0; i < existingKeys.length; i++) {
            const k = existingKeys[i];
            next[k] = _items[k];
        }

        const prevUses = Array.isArray(next[itemId]) ? next[itemId].slice() : [];
        prevUses.push(now);
        next[itemId] = prevUses.length > maxPerItem
            ? prevUses.slice(-maxPerItem)
            : prevUses;

        const keys = Object.keys(next);
        if (keys.length > maxItems) {
            const scored = keys.map(k => ({ id: k, score: _computeScore(next[k], now) }));
            scored.sort((a, b) => b.score - a.score);
            const pruned = {};
            for (let j = 0; j < maxItems; j++)
                pruned[scored[j].id] = next[scored[j].id];
            _items = pruned;
        } else {
            _items = next;
        }

        revision++;
        _save();
    }

    function _loadFromText(txt) {
        _loaded = true;
        if (!txt || txt.trim() === "")
            return;
        try {
            const parsed = JSON.parse(txt);
            if (!parsed || typeof parsed !== "object" || !parsed.items || typeof parsed.items !== "object")
                return;
            const maxPerItem = _maxHistoryPerItem();
            const clean = {};
            const keys = Object.keys(parsed.items);
            for (let i = 0; i < keys.length; i++) {
                const k = keys[i];
                const rawUses = parsed.items[k];
                if (!Array.isArray(rawUses))
                    continue;
                const validUses = [];
                for (let j = 0; j < rawUses.length; j++) {
                    const ts = rawUses[j];
                    if (typeof ts === "number" && isFinite(ts))
                        validUses.push(ts);
                }
                if (validUses.length > 0) {
                    clean[k] = validUses.length > maxPerItem
                        ? validUses.slice(-maxPerItem)
                        : validUses;
                }
            }
            _items = clean;
            revision++;
        } catch (e) {
            _items = ({});
        }
    }

    function _save() {
        if (!stateDir || !historyPath)
            return;
        if (!_dirReady) {
            _pendingSave = true;
            if (!dirMaker.running)
                dirMaker.running = true;
            return;
        }
        _pendingSave = false;
        historyFile.setText(JSON.stringify({ version: 1, items: _items }));
    }

    Process {
        id: dirMaker
        command: ["mkdir", "-p", "-m", "700", root.stateDir]
        running: false
        onExited: exitCode => {
            if (exitCode === 0) {
                root._dirReady = true;
                if (root._pendingSave)
                    root._save();
            }
        }
    }

    FileView {
        id: historyFile
        path: root.historyPath
        blockLoading: true
        printErrors: false
        onLoaded: {
            if (!root._loaded)
                root._loadFromText(text());
        }
    }

    Component.onCompleted: {
        if (!_loaded)
            _loadFromText(historyFile.text());
        dirMaker.running = true;
    }
}
