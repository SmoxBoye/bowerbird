pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

Singleton {
    id: root

    property bool bannerVisible: false
    property bool vignetteVisible: false
    property string currentQuip: ""
    property string currentTimeLabel: ""
    property double _snoozeUntilMs: 0
    property string _lastQuip: ""

    readonly property var _gentleQuips: [
        "Time to wind down — your pillow misses you.",
        "Good time to call it a night while you still feel responsible.",
        "Save your work, close the tabs, go horizontal.",
        "Future-you would really appreciate a win tonight.",
        "Nothing productive happens in the next 30 minutes of scrolling.",
        "Your bed has a 100% approval rating. Go check it out.",
        "Log off while you still remember what morning feels like."
    ]

    readonly property var _sassyQuips: [
        "You said 'five more minutes' twenty minutes ago.",
        "Tomorrow-you is already drafting a strongly worded complaint.",
        "That thing you're doing? It'll still be there tomorrow.",
        "Your circadian rhythm just filed a P0 bug report.",
        "Bold strategy staying up on a weeknight. Let's see how tomorrow feels.",
        "Even your CPU wants to enter suspend mode.",
        "Wrapping up means closing windows, not opening three more.",
        "Every minute now costs two cups of coffee tomorrow."
    ]

    readonly property var _lowHealthQuips: [
        "Seriously, close everything and go to bed.",
        "Bed. Now. No negotiations.",
        "Your brain is running on swap memory right now.",
        "Warning: tomorrow's coffee budget has been exceeded.",
        "0/10 doctors recommend whatever you're still doing.",
        "'Just one more thing' is a lie and you know it.",
        "Achievement unlocked: Regretting this tomorrow morning.",
        "Nothing on this monitor is worth tomorrow's headache.",
        "The screen is glowing, your eyes are dry, go to bed."
    ]

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    FileView {
        id: stateFile
        path: Quickshell.statePath("bedtime.json")
        blockLoading: true
        printErrors: false
        onAdapterUpdated: writeAdapter()

        JsonAdapter {
            id: stateAdapter
            property string dismissedNightKey: ""
        }
    }

    function _formatDateKey(d) {
        const y = d.getFullYear();
        const m = String(d.getMonth() + 1).padStart(2, "0");
        const day = String(d.getDate()).padStart(2, "0");
        return y + "-" + m + "-" + day;
    }

    function _eveningDate(now) {
        const d = new Date(now.getTime());
        if (d.getHours() < Config.bedtime.endHour)
            d.setDate(d.getDate() - 1);
        return d;
    }

    function _dayEnabled(dayOfWeek) {
        const days = Config.bedtime.days;
        for (let i = 0; i < days.length; i++) {
            if (days[i] === dayOfWeek)
                return true;
        }
        return false;
    }

    readonly property string currentNightKey: _formatDateKey(_eveningDate(clock.date))

    readonly property bool inScheduleWindow: {
        if (!Config.bedtime.enabled)
            return false;
        const now = clock.date;
        const evening = _eveningDate(now);
        if (!_dayEnabled(evening.getDay()))
            return false;

        const mins = now.getHours() * 60 + now.getMinutes();
        const startMins = Config.bedtime.startHour * 60 + Config.bedtime.startMinute;
        const endMins = Config.bedtime.endHour * 60;
        return mins >= startMins || mins < endMins;
    }

    readonly property bool inLowHealthWindow: {
        if (!inScheduleWindow)
            return false;
        const now = clock.date;
        const mins = now.getHours() * 60 + now.getMinutes();
        const lowMins = Config.bedtime.lowHealthHour * 60 + Config.bedtime.lowHealthMinute;
        const endMins = Config.bedtime.endHour * 60;
        return mins >= lowMins || mins < endMins;
    }

    readonly property bool dismissedTonight: stateAdapter.dismissedNightKey === currentNightKey && currentNightKey !== ""
    readonly property bool isSnoozed: _snoozeUntilMs > 0 && clock.date.getTime() < _snoozeUntilMs
    readonly property bool active: inScheduleWindow && !dismissedTonight && !isSnoozed
    readonly property bool lowHealth: active && inLowHealthWindow

    function _pickQuip() {
        const now = clock.date;
        const mins = now.getHours() * 60 + now.getMinutes();
        const startMins = Config.bedtime.startHour * 60 + Config.bedtime.startMinute;
        const pool = inLowHealthWindow
            ? _lowHealthQuips
            : ((mins >= startMins + 30 || mins < Config.bedtime.endHour * 60) ? _sassyQuips : _gentleQuips);

        if (pool.length === 0)
            return "Go to bed!";
        if (pool.length === 1)
            return pool[0];

        let pick = pool[Math.floor(Math.random() * pool.length)];
        if (pick === _lastQuip) {
            const idx = (pool.indexOf(pick) + 1) % pool.length;
            pick = pool[idx];
        }
        _lastQuip = pick;
        return pick;
    }

    function triggerVignette() {
        if (!lowHealth)
            return;
        vignetteVisible = true;
        vignetteHideTimer.interval = Math.max(2000, Config.bedtime.vignetteDurationMs);
        vignetteHideTimer.restart();
    }

    function triggerNudge() {
        currentQuip = _pickQuip();
        currentTimeLabel = Qt.formatDateTime(new Date(), "HH:mm");
        bannerVisible = true;
        bannerHideTimer.interval = Math.max(2500, Config.bedtime.nudgeDurationMs);
        bannerHideTimer.restart();
        if (lowHealth)
            triggerVignette();
    }

    function snooze() {
        const ms = Math.max(1, Config.bedtime.snoozeMinutes) * 60 * 1000;
        _snoozeUntilMs = Date.now() + ms;
        bannerVisible = false;
        bannerHideTimer.stop();
        vignetteVisible = false;
        vignetteHideTimer.stop();
        snoozeWakeTimer.interval = ms;
        snoozeWakeTimer.restart();
    }

    function dismissTonight() {
        stateAdapter.dismissedNightKey = currentNightKey;
        _snoozeUntilMs = 0;
        snoozeWakeTimer.stop();
        bannerVisible = false;
        bannerHideTimer.stop();
        vignetteVisible = false;
        vignetteHideTimer.stop();
    }

    function reenableTonight() {
        stateAdapter.dismissedNightKey = "";
        _snoozeUntilMs = 0;
        snoozeWakeTimer.stop();
    }

    onActiveChanged: {
        if (active) {
            nudgeTimer.restart();
            triggerNudge();
        } else {
            nudgeTimer.stop();
            bannerVisible = false;
            bannerHideTimer.stop();
            vignetteVisible = false;
            vignetteHideTimer.stop();
        }
    }

    onLowHealthChanged: {
        if (lowHealth) {
            vignetteTimer.restart();
            triggerVignette();
        } else {
            vignetteTimer.stop();
            vignetteVisible = false;
            vignetteHideTimer.stop();
        }
    }

    Timer {
        id: nudgeTimer
        interval: Math.max(1, Config.bedtime.nudgeIntervalMinutes) * 60 * 1000
        running: root.active
        repeat: true
        onTriggered: {
            if (root.active)
                root.triggerNudge();
        }
    }

    Timer {
        id: bannerHideTimer
        interval: Math.max(2500, Config.bedtime.nudgeDurationMs)
        repeat: false
        onTriggered: root.bannerVisible = false
    }

    Timer {
        id: vignetteTimer
        interval: Math.max(1, Config.bedtime.vignetteIntervalMinutes) * 60 * 1000
        running: root.lowHealth
        repeat: true
        onTriggered: {
            if (root.lowHealth)
                root.triggerVignette();
        }
    }

    Timer {
        id: vignetteHideTimer
        interval: Math.max(2000, Config.bedtime.vignetteDurationMs)
        repeat: false
        onTriggered: root.vignetteVisible = false
    }

    Timer {
        id: snoozeWakeTimer
        repeat: false
        onTriggered: {
            root._snoozeUntilMs = 0;
        }
    }

    Component.onCompleted: {
        if (active)
            startupNudgeTimer.start();
    }

    Timer {
        id: startupNudgeTimer
        interval: 1500
        repeat: false
        onTriggered: {
            if (root.active)
                root.triggerNudge();
        }
    }
}
