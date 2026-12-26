pragma Singleton

import QtQuick
import Quickshell
import qs.config

Singleton {
    id: root

    // Array of { id, label, totalSeconds, remainingSeconds, paused, finished, finishedAt }
    property var timers: []
    property int _nextId: 1
    property int revision: 0

    readonly property bool hasTimers: timers.length > 0
    readonly property bool hasRunning: {
        for (let i = 0; i < timers.length; i++) {
            if (!timers[i].paused && !timers[i].finished)
                return true;
        }
        return false;
    }

    readonly property bool hasFinished: {
        for (let i = 0; i < timers.length; i++) {
            if (timers[i].finished)
                return true;
        }
        return false;
    }

    // Soonest-finishing (or already finished) timer to display in the bar pill
    readonly property var primaryTimer: {
        if (timers.length === 0)
            return null;
        let best = timers[0];
        for (let i = 1; i < timers.length; i++) {
            const t = timers[i];
            if (t.finished && !best.finished) {
                best = t;
            } else if (t.finished === best.finished && t.remainingSeconds < best.remainingSeconds) {
                best = t;
            }
        }
        return best;
    }

    function formatRemaining(totalSec) {
        const s = Math.max(0, Math.round(totalSec || 0));
        const hrs = Math.floor(s / 3600);
        const mins = Math.floor((s % 3600) / 60);
        const secs = s % 60;
        const pad = n => (n < 10 ? "0" : "") + n;
        if (hrs > 0)
            return hrs + ":" + pad(mins) + ":" + pad(secs);
        return pad(mins) + ":" + pad(secs);
    }

    function formatShortDuration(totalSec) {
        const s = Math.max(0, Math.round(totalSec || 0));
        const hrs = Math.floor(s / 3600);
        const mins = Math.floor((s % 3600) / 60);
        const secs = s % 60;
        const parts = [];
        if (hrs > 0) parts.push(hrs + "h");
        if (mins > 0) parts.push(mins + "m");
        if (secs > 0 || parts.length === 0) parts.push(secs + "s");
        return parts.join(" ");
    }

    // Parses queries like "15m pasta", "1h30m", "2m 30s tea", "5:00", "25", "90s"
    function parseInput(raw) {
        const str = String(raw || "").trim();
        if (!str)
            return null;

        // 1. Colon format at start: "5:00 label" or "1:30:00 label"
        const colonMatch = str.match(/^(\d+):(\d{1,2})(?::(\d{1,2}))?(?:\s+(.*))?$/);
        if (colonMatch) {
            let total = 0;
            if (colonMatch[3] !== undefined) {
                total = parseInt(colonMatch[1], 10) * 3600
                    + parseInt(colonMatch[2], 10) * 60
                    + parseInt(colonMatch[3], 10);
            } else {
                total = parseInt(colonMatch[1], 10) * 60
                    + parseInt(colonMatch[2], 10);
            }
            if (total > 0 && total <= 86400) {
                return { seconds: total, label: (colonMatch[4] || "").trim() };
            }
        }

        // 2. Unit tokens at start: "1h 30m 10s label" or "15m pasta" or "90s"
        const tokenRe = /^((?:\d+(?:\.\d+)?\s*(?:h|hr|hrs|hour|hours|m|min|mins|minute|minutes|s|sec|secs|second|seconds)(?=\s|\d|$)\s*)+)(.*)$/i;
        const m = str.match(tokenRe);
        if (m) {
            const durPart = m[1];
            const label = (m[2] || "").trim();
            const pieceRe = /(\d+(?:\.\d+)?)\s*(h|hr|hrs|hour|hours|m|min|mins|minute|minutes|s|sec|secs|second|seconds)(?=\s|\d|$)/gi;
            let total = 0;
            let pm;
            while ((pm = pieceRe.exec(durPart)) !== null) {
                const val = parseFloat(pm[1]);
                const unit = pm[2].toLowerCase();
                if (unit.startsWith("h"))
                    total += val * 3600;
                else if (unit.startsWith("m"))
                    total += val * 60;
                else
                    total += val;
            }
            total = Math.round(total);
            if (total > 0 && total <= 86400)
                return { seconds: total, label: label };
        }

        // 3. Bare number at start -> minutes: "15 pasta" or "25"
        const bareMatch = str.match(/^(\d+(?:\.\d+)?)(?:\s+(.*))?$/);
        if (bareMatch) {
            const mins = parseFloat(bareMatch[1]);
            const total = Math.round(mins * 60);
            if (total > 0 && total <= 86400)
                return { seconds: total, label: (bareMatch[2] || "").trim() };
        }

        return null;
    }

    function start(seconds, label) {
        const secs = Math.max(1, Math.round(seconds || 0));
        const id = _nextId++;
        const now = Date.now();
        const next = timers.slice();
        next.push({
            id: id,
            label: String(label || "").trim(),
            totalSeconds: secs,
            remainingSeconds: secs,
            endAtMs: now + secs * 1000,
            paused: false,
            finished: false,
            finishedAt: 0
        });
        timers = next;
        revision++;
        return id;
    }

    function startFromQuery(query) {
        const parsed = parseInput(query);
        if (!parsed)
            return -1;
        return start(parsed.seconds, parsed.label);
    }

    function togglePause(id) {
        const now = Date.now();
        const next = [];
        for (let i = 0; i < timers.length; i++) {
            const t = timers[i];
            if (t.id === id) {
                if (t.finished)
                    continue; // clicking finished timer dismisses it
                if (t.paused) {
                    next.push(Object.assign({}, t, {
                        paused: false,
                        endAtMs: now + t.remainingSeconds * 1000
                    }));
                } else {
                    const rem = Math.max(1, Math.ceil((t.endAtMs - now) / 1000));
                    next.push(Object.assign({}, t, {
                        paused: true,
                        remainingSeconds: rem
                    }));
                }
            } else {
                next.push(t);
            }
        }
        timers = next;
        revision++;
    }

    function cancel(id) {
        timers = timers.filter(t => t.id !== id);
        revision++;
    }

    function cancelAll() {
        timers = [];
        revision++;
    }

    function _playChime() {
        if (!Config.timers.playSound || Notifications.dnd)
            return;
        const path = Config.timers.soundPath || "/run/current-system/sw/share/sounds/freedesktop/stereo/complete.oga";
        if (!path)
            return;
        Quickshell.execDetached(["sh", "-c", "[ -r \"$1\" ] && command -v pw-play >/dev/null 2>&1 && pw-play -- \"$1\"", "bowerbird-chime", path]);
    }

    function _onTimerFinished(t) {
        const title = t.label ? ("Timer Done: " + t.label) : "Timer Finished";
        const body = formatShortDuration(t.totalSeconds) + " timer has completed.";
        if (Config.modules.notifications)
            Notifications.sendTestNotification("Timer", title, body, "normal");
        _playChime();
    }

    Timer {
        id: tickTimer
        interval: 1000
        running: root.hasRunning || root.hasFinished
        repeat: true
        onTriggered: {
            const now = Date.now();
            const next = [];
            let changed = false;

            for (let i = 0; i < root.timers.length; i++) {
                const t = root.timers[i];
                if (t.finished) {
                    // Auto-clear finished banner pill after 20s
                    if (now - t.finishedAt < 20000)
                        next.push(t);
                    else
                        changed = true;
                    continue;
                }
                if (t.paused) {
                    next.push(t);
                    continue;
                }

                const rem = Math.max(0, Math.ceil((t.endAtMs - now) / 1000));
                if (rem <= 0) {
                    changed = true;
                    const done = Object.assign({}, t, {
                        remainingSeconds: 0,
                        finished: true,
                        finishedAt: now
                    });
                    next.push(done);
                    root._onTimerFinished(done);
                } else {
                    if (rem !== t.remainingSeconds)
                        changed = true;
                    next.push(Object.assign({}, t, { remainingSeconds: rem }));
                }
            }

            if (changed) {
                root.timers = next;
                root.revision++;
            }
        }
    }
}
