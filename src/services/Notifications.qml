pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import qs.config

Singleton {
    id: root

    // All stored notifications (newest first), each is an Entry QtObject
    property var entries: []
    property int _popupRev: 0
    property int _countsRev: 0
    property int _testSeq: 0
    property int timeRev: 0

    // Persistent DND & manual stream-privacy blur state
    FileView {
        id: stateFile
        path: Quickshell.statePath("notifications.json")
        blockLoading: true
        printErrors: false
        onAdapterUpdated: writeAdapter()

        JsonAdapter {
            id: stateAdapter
            property bool dnd: false
            property bool manualPrivacyBlur: false
        }
    }

    readonly property bool serverActive: serverLoader.status === Loader.Ready && serverLoader.item !== null
    readonly property bool dnd: stateAdapter.dnd
    readonly property bool manualPrivacyBlur: stateAdapter.manualPrivacyBlur

    // Streaming / screen-share detection via Privacy service
    readonly property var streamingApps: {
        const out = [];
        const add = list => {
            if (!list)
                return;
            for (let i = 0; i < list.length; i++) {
                const name = String(list[i] || "").trim();
                if (name && out.indexOf(name) === -1)
                    out.push(name);
            }
        };
        add(Privacy.screenApps);
        add(Privacy.remoteDesktopApps);
        return out;
    }

    readonly property bool streamDetected: Privacy.screenActive || Privacy.remoteDesktopActive

    readonly property bool privacyBlurActive: {
        if (manualPrivacyBlur)
            return true;
        const mode = String(Config.notifications.blurMode || "auto").toLowerCase();
        if (mode === "always")
            return true;
        if (mode === "off")
            return false;
        return Config.notifications.blurWhenStreaming && streamDetected;
    }

    readonly property string privacyBlurReason: {
        if (streamDetected) {
            const apps = streamingApps;
            if (apps.length > 0)
                return "Sharing (" + apps.join(", ") + ")";
            return "Screen share active";
        }
        if (manualPrivacyBlur)
            return "Manual privacy blur";
        if (String(Config.notifications.blurMode || "").toLowerCase() === "always")
            return "Privacy blur always on";
        return "";
    }

    // Re-hide any previously peeked notifications the instant streaming/blur engages
    onPrivacyBlurActiveChanged: {
        if (privacyBlurActive)
            hideAllRevealed();
    }

    // Clear unread badge whenever the user opens the Notification Center
    Connections {
        target: ShellState
        function onNotificationsOpenChanged() {
            if (ShellState.notificationsOpen)
                root.markAllRead();
        }
    }

    readonly property var activePopups: {
        const _r = _popupRev;
        const list = entries;
        const cap = Math.max(1, Config.notifications.maxPopups);
        const out = [];
        for (let i = 0; i < list.length && out.length < cap; i++) {
            const e = list[i];
            if (e && e.popupVisible)
                out.push(e);
        }
        return out;
    }

    readonly property int totalCount: {
        const _r = _countsRev;
        return entries.length;
    }

    readonly property int unreadCount: {
        const _r = _countsRev;
        const list = entries;
        let count = 0;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].unread)
                count++;
        }
        return count;
    }

    readonly property bool hasUnreadCritical: {
        const _r = _countsRev;
        const list = entries;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].unread && list[i].urgency === "critical")
                return true;
        }
        return false;
    }

    readonly property bool hasTickingPopups: {
        const _r = _popupRev;
        if (ShellState.notificationsOpen)
            return false;
        const list = entries;
        for (let i = 0; i < list.length; i++) {
            const e = list[i];
            if (e && e.popupVisible && e.popupTimeoutMs > 0)
                return true;
        }
        return false;
    }

    Component {
        id: entryComponent

        QtObject {
            property string key: ""
            property int notifId: 0
            property var notification: null
            property string appName: "Notification"
            property string desktopEntry: ""
            property string appIcon: ""
            property string image: ""
            property string summary: ""
            property string body: ""
            property string urgency: "normal" // "low" | "normal" | "critical"
            property double timestamp: 0
            property bool isTransient: false
            property bool isResident: false
            property bool hasInlineReply: false
            property string inlineReplyPlaceholder: "Reply..."
            property var actions: []          // [{ identifier, text, action }]
            property var defaultAction: null  // NotificationAction or null
            property bool popupVisible: false
            property int popupTimeoutMs: 5000
            property int popupRemainingMs: 5000
            property bool popupHovered: false
            property bool unread: true
            property bool revealed: false
        }
    }

    Loader {
        id: serverLoader
        active: Config.modules.notifications

        sourceComponent: Component {
            NotificationServer {
                keepOnReload: true
                bodySupported: true
                bodyMarkupSupported: false
                bodyHyperlinksSupported: false
                bodyImagesSupported: false
                imageSupported: true
                actionsSupported: true
                actionIconsSupported: false
                persistenceSupported: true
                inlineReplySupported: true

                onNotification: n => root._handleIncoming(n)
            }
        }
    }

    function _urgencyString(u) {
        if (u === NotificationUrgency.Critical)
            return "critical";
        if (u === NotificationUrgency.Low)
            return "low";
        return "normal";
    }

    function _cleanText(raw) {
        if (!raw)
            return "";
        return String(raw)
            .replace(/<br\s*\/?>/gi, "\n")
            .replace(/<\/?(b|i|u|strong|em|a|span|p|div)[^>]*>/gi, "")
            .replace(/&amp;/g, "&")
            .replace(/&lt;/g, "<")
            .replace(/&gt;/g, ">")
            .replace(/&quot;/g, "\"")
            .replace(/&#39;/g, "'")
            .replace(/&apos;/g, "'")
            .trim();
    }

    function _resolveAppName(rawAppName, desktopEntry) {
        const clean = String(rawAppName || "").trim();
        const de = String(desktopEntry || "").trim();
        if (de) {
            const entry = DesktopEntries.byId(de) || DesktopEntries.heuristicLookup(de);
            if (entry && entry.name && (!clean || clean === clean.toLowerCase()))
                return entry.name;
        }
        if (clean)
            return clean;
        if (de)
            return de;
        return "Notification";
    }

    function _resolveIconSource(rawIcon, desktopEntry, appName) {
        const icon = String(rawIcon || "").trim();
        if (icon) {
            if (icon.startsWith("file://") || icon.startsWith("image://") || icon.startsWith("qrc://"))
                return icon;
            if (icon.startsWith("/"))
                return "file://" + icon;
            const resolved = Quickshell.iconPath(icon, true);
            if (resolved)
                return resolved;
        }

        const candidates = [];
        const de = String(desktopEntry || "").trim();
        const app = String(appName || "").trim();
        if (de)
            candidates.push(de);
        if (app)
            candidates.push(app);

        for (let i = 0; i < candidates.length; i++) {
            const c = candidates[i];
            const entry = DesktopEntries.byId(c) || DesktopEntries.heuristicLookup(c);
            if (entry && entry.icon) {
                const path = Quickshell.iconPath(entry.icon, true);
                if (path)
                    return path;
            }
            const direct = Quickshell.iconPath(c.toLowerCase(), true);
            if (direct)
                return direct;
        }
        return "";
    }

    function _resolveImageSource(rawImage) {
        const img = String(rawImage || "").trim();
        if (!img)
            return "";
        if (img.startsWith("file://") || img.startsWith("image://") || img.startsWith("qrc://"))
            return img;
        if (img.startsWith("/"))
            return "file://" + img;
        return "";
    }

    function _computeTimeoutMs(urgency, expireTimeoutSec) {
        if (urgency === "critical")
            return Math.max(0, Config.notifications.criticalTimeoutMs);

        if (Config.notifications.respectAppTimeout
            && typeof expireTimeoutSec === "number"
            && expireTimeoutSec > 0) {
            const ms = Math.round(expireTimeoutSec * 1000);
            const lo = Math.max(500, Config.notifications.minTimeoutMs);
            const hi = Math.max(lo, Config.notifications.maxTimeoutMs);
            return Math.max(lo, Math.min(hi, ms));
        }

        if (urgency === "low")
            return Math.max(0, Config.notifications.lowTimeoutMs);

        return Math.max(0, Config.notifications.defaultTimeoutMs);
    }

    function _extractActions(n) {
        const buttons = [];
        let defAction = null;
        const raw = (n && n.actions) ? n.actions : [];
        for (let i = 0; i < raw.length; i++) {
            const act = raw[i];
            if (!act)
                continue;
            const id = String(act.identifier || "");
            const text = String(act.text || "").trim();
            if (id === "default") {
                defAction = act;
                continue;
            }
            if (text.length > 0) {
                buttons.push({
                    identifier: id,
                    text: text,
                    action: act
                });
            }
        }
        return { buttons: buttons, defaultAction: defAction };
    }

    function _isAppExemptFromBlur(entry) {
        if (!entry)
            return false;
        const list = Config.notifications.blurExemptApps;
        if (!list || list.length === 0)
            return false;
        const appLower = String(entry.appName || "").toLowerCase();
        const deLower = String(entry.desktopEntry || "").toLowerCase();
        for (let i = 0; i < list.length; i++) {
            const pattern = String(list[i] || "").trim().toLowerCase();
            if (!pattern)
                continue;
            if (appLower === pattern || deLower === pattern || appLower.includes(pattern))
                return true;
        }
        return false;
    }

    function shouldBlurEntry(entry, inCenter) {
        if (!entry || !privacyBlurActive)
            return false;
        if (inCenter && !Config.notifications.blurInCenter)
            return false;
        if (entry.revealed)
            return false;
        if (_isAppExemptFromBlur(entry))
            return false;
        return true;
    }

    function canRevealEntry(entry, inCenter) {
        if (!entry || !privacyBlurActive)
            return false;
        if (inCenter && !Config.notifications.blurInCenter)
            return false;
        return !_isAppExemptFromBlur(entry);
    }

    function formatRelativeTime(tsMs, _tick) {
        if (!tsMs || tsMs <= 0)
            return "";
        const diffSec = Math.max(0, Math.floor((Date.now() - tsMs) / 1000));
        if (diffSec < 45)
            return "now";
        const mins = Math.floor(diffSec / 60);
        if (mins < 60)
            return mins + "m ago";
        const hrs = Math.floor(mins / 60);
        if (hrs < 24)
            return hrs + "h ago";
        const days = Math.floor(hrs / 24);
        return days + "d ago";
    }

    function _handleIncoming(n) {
        if (!n)
            return;

        // Track so actions, images, and history remain valid after popup hides
        n.tracked = true;

        const urgency = _urgencyString(n.urgency);
        const de = String(n.desktopEntry || "");
        const appName = _resolveAppName(n.appName, de);
        const appIcon = _resolveIconSource(n.appIcon, de, appName);
        const image = _resolveImageSource(n.image);
        const summary = _cleanText(n.summary);
        const body = _cleanText(n.body);
        const actInfo = _extractActions(n);
        const timeoutMs = _computeTimeoutMs(urgency, n.expireTimeout);
        const isReloaded = !!n.lastGeneration;
        const allowPopup = !isReloaded
            && !ShellState.locked
            && !ShellState.notificationsOpen
            && (!dnd || (urgency === "critical" && Config.notifications.dndAllowCritical));

        // Check if updating an existing tracked notification by ID
        let existingIdx = -1;
        for (let i = 0; i < entries.length; i++) {
            if (entries[i] && entries[i].notification && entries[i].notifId === n.id) {
                existingIdx = i;
                break;
            }
        }

        let entry;
        let needConnect = false;
        if (existingIdx >= 0) {
            entry = entries[existingIdx];
            if (entry.notification && entry.notification !== n) {
                try { entry.notification.tracked = false; } catch (e) {}
                needConnect = true;
            }
        } else {
            entry = entryComponent.createObject(root, {
                key: "n-" + n.id + "-" + Date.now(),
                notifId: n.id,
                notification: n
            });
            needConnect = true;
        }

        entry.notification = n;
        if (needConnect) {
            // Remove automatically if the remote app explicitly closes this specific notification instance
            const boundKey = entry.key;
            const boundNotif = n;
            n.closed.connect(reason => {
                root._onNotificationClosed(boundKey, boundNotif, reason);
            });
        }
        entry.appName = appName;
        entry.desktopEntry = de;
        entry.appIcon = appIcon;
        entry.image = image;
        entry.summary = summary || appName;
        entry.body = body;
        entry.urgency = urgency;
        entry.timestamp = Date.now();
        entry.isTransient = !!n.transient;
        entry.isResident = !!n.resident;
        entry.hasInlineReply = !!n.hasInlineReply;
        entry.inlineReplyPlaceholder = String(n.inlineReplyPlaceholder || "").trim() || "Reply...";
        entry.actions = actInfo.buttons;
        entry.defaultAction = actInfo.defaultAction;
        entry.popupTimeoutMs = timeoutMs;
        entry.popupRemainingMs = timeoutMs;
        entry.popupHovered = false;
        entry.popupVisible = allowPopup;
        entry.unread = !isReloaded && !ShellState.notificationsOpen;
        entry.revealed = false;

        const next = [];
        next.push(entry);
        for (let j = 0; j < entries.length; j++) {
            if (j !== existingIdx)
                next.push(entries[j]);
        }

        // Enforce history cap (drop oldest non-popup entries first)
        const cap = Math.max(5, Config.notifications.maxHistory);
        while (next.length > cap) {
            const removed = next.pop();
            if (removed) {
                if (removed.notification) {
                    try { removed.notification.tracked = false; } catch (e) {}
                }
                removed.destroy();
            }
        }

        entries = next;
        _popupRev++;
        _countsRev++;
    }

    function _onNotificationClosed(entryKey, closedNotif, reason) {
        if (!entryKey)
            return;
        let idx = -1;
        for (let i = 0; i < entries.length; i++) {
            if (entries[i] && entries[i].key === entryKey) {
                idx = i;
                break;
            }
        }
        if (idx < 0)
            return;
        const entry = entries[idx];
        if (closedNotif && entry.notification !== closedNotif)
            return;
        const next = entries.slice(0, idx).concat(entries.slice(idx + 1));
        entries = next;
        entry.notification = null;
        entry.destroy();
        _popupRev++;
        _countsRev++;
    }

    function hidePopup(entry) {
        if (!entry)
            return;
        if (entry.isTransient) {
            if (entry.notification) {
                try { entry.notification.expire(); } catch (e) {}
                // Fallback removal in case synthetic or already untracked
                if (entries.indexOf(entry) >= 0)
                    _removeEntry(entry);
            } else {
                _removeEntry(entry);
            }
            return;
        }
        if (entry.popupVisible) {
            entry.popupVisible = false;
            entry.popupHovered = false;
            _popupRev++;
        }
    }

    function dismissEntry(entry) {
        if (!entry)
            return;
        const n = entry.notification;
        _removeEntry(entry);
        if (n) {
            try { n.dismiss(); } catch (e) {}
        }
    }

    function _removeEntry(entry) {
        const idx = entries.indexOf(entry);
        if (idx < 0)
            return;
        entries = entries.slice(0, idx).concat(entries.slice(idx + 1));
        entry.notification = null;
        entry.destroy();
        _popupRev++;
        _countsRev++;
    }

    function dismissAllPopups() {
        let changed = false;
        const toExpire = [];
        for (let i = 0; i < entries.length; i++) {
            const e = entries[i];
            if (e && e.popupVisible) {
                if (e.isTransient) {
                    toExpire.push(e);
                } else {
                    e.popupVisible = false;
                    e.popupHovered = false;
                    changed = true;
                }
            }
        }
        for (let j = 0; j < toExpire.length; j++)
            hidePopup(toExpire[j]);
        if (changed)
            _popupRev++;
    }

    function clearAll() {
        const copy = entries.slice();
        entries = [];
        _popupRev++;
        _countsRev++;
        for (let i = 0; i < copy.length; i++) {
            const e = copy[i];
            if (!e)
                continue;
            const n = e.notification;
            e.notification = null;
            if (n) {
                try { n.dismiss(); } catch (err) {}
            }
            e.destroy();
        }
    }

    function invokeAction(entry, actionObj) {
        if (!entry || !actionObj)
            return;
        try {
            if (typeof actionObj.invoke === "function")
                actionObj.invoke();
        } catch (e) {}

        if (!entry.isResident)
            dismissEntry(entry);
        else
            hidePopup(entry);
    }

    function invokeDefault(entry) {
        if (!entry)
            return;
        if (entry.defaultAction) {
            invokeAction(entry, entry.defaultAction);
            return;
        }
        if (entry.popupVisible)
            hidePopup(entry);
    }

    function sendReply(entry, text) {
        if (!entry)
            return false;
        const trimmed = String(text || "").trim();
        if (!trimmed)
            return false;
        if (entry.notification && entry.hasInlineReply) {
            try {
                entry.notification.sendInlineReply(trimmed);
            } catch (e) {
                return false;
            }
        }
        if (!entry.isResident)
            dismissEntry(entry);
        else
            hidePopup(entry);
        return true;
    }

    function toggleReveal(entry) {
        if (!entry)
            return;
        entry.revealed = !entry.revealed;
    }

    function hideAllRevealed() {
        for (let i = 0; i < entries.length; i++) {
            if (entries[i] && entries[i].revealed)
                entries[i].revealed = false;
        }
    }

    function markAllRead() {
        let changed = false;
        for (let i = 0; i < entries.length; i++) {
            if (entries[i] && entries[i].unread) {
                entries[i].unread = false;
                changed = true;
            }
        }
        if (changed)
            _countsRev++;
    }

    function setPopupHovered(entry, hovered) {
        if (!entry)
            return;
        entry.popupHovered = !!hovered;
    }

    function toggleDnd() {
        stateAdapter.dnd = !stateAdapter.dnd;
    }

    function setDnd(enabled) {
        stateAdapter.dnd = !!enabled;
    }

    function toggleManualBlur() {
        stateAdapter.manualPrivacyBlur = !stateAdapter.manualPrivacyBlur;
    }

    function setManualBlur(enabled) {
        stateAdapter.manualPrivacyBlur = !!enabled;
    }

    // IPC / testing helper so popups, critical styling, and streaming blur can be previewed directly
    function sendTestNotification(app, summary, body, urgency) {
        _testSeq++;
        const uRaw = String(urgency || "normal").toLowerCase();
        const u = (uRaw === "critical" || uRaw === "low") ? uRaw : "normal";
        const appLabel = String(app || "").trim() || "Bowerbird";
        const sumLabel = String(summary || "").trim() || "Test notification";
        const bodyLabel = String(body || "").trim() || "Direct message preview — check streaming blur or click to dismiss.";
        const timeoutMs = _computeTimeoutMs(u, -1);
        const allowPopup = !ShellState.notificationsOpen
            && (!dnd || (u === "critical" && Config.notifications.dndAllowCritical));

        const entry = entryComponent.createObject(root, {
            key: "test-" + _testSeq + "-" + Date.now(),
            notifId: -_testSeq,
            notification: null,
            appName: appLabel,
            desktopEntry: "",
            appIcon: _resolveIconSource("", "", appLabel),
            image: "",
            summary: sumLabel,
            body: bodyLabel,
            urgency: u,
            timestamp: Date.now(),
            isTransient: false,
            isResident: false,
            hasInlineReply: false,
            inlineReplyPlaceholder: "Reply...",
            actions: [],
            defaultAction: null,
            popupTimeoutMs: timeoutMs,
            popupRemainingMs: timeoutMs,
            popupHovered: false,
            popupVisible: allowPopup,
            unread: !ShellState.notificationsOpen,
            revealed: false
        });

        const next = [entry].concat(entries);
        const cap = Math.max(5, Config.notifications.maxHistory);
        while (next.length > cap) {
            const removed = next.pop();
            if (removed) {
                if (removed.notification) {
                    try { removed.notification.tracked = false; } catch (e) {}
                }
                removed.destroy();
            }
        }
        entries = next;
        _popupRev++;
        _countsRev++;
    }

    function statusJson() {
        return JSON.stringify({
            serverActive: serverActive,
            total: totalCount,
            unread: unreadCount,
            activePopups: activePopups.length,
            dnd: dnd,
            privacyBlurActive: privacyBlurActive,
            manualPrivacyBlur: manualPrivacyBlur,
            streamDetected: streamDetected,
            streamingApps: streamingApps
        });
    }

    // Smooth 100ms countdown ticker for visible non-sticky popups (pauses on hover)
    Timer {
        id: popupTickTimer
        interval: 100
        running: root.hasTickingPopups
        repeat: true
        onTriggered: {
            const list = root.entries;
            const expired = [];
            for (let i = 0; i < list.length; i++) {
                const e = list[i];
                if (!e || !e.popupVisible || e.popupTimeoutMs <= 0 || e.popupHovered)
                    continue;
                const nextMs = e.popupRemainingMs - interval;
                if (nextMs <= 0) {
                    e.popupRemainingMs = 0;
                    expired.push(e);
                } else {
                    e.popupRemainingMs = nextMs;
                }
            }
            for (let j = 0; j < expired.length; j++)
                root.hidePopup(expired[j]);
        }
    }

    // Refresh relative timestamps ("2m ago") while the center is open
    Timer {
        interval: 30000
        running: ShellState.notificationsOpen && root.totalCount > 0
        repeat: true
        onTriggered: root.timeRev++
    }
}
