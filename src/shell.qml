import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config
import qs.services
import qs.modules.bar
import qs.modules.bedtime
import qs.modules.launcher
import qs.modules.lock
import qs.modules.notifications
import qs.modules.osd

ShellRoot {
    id: root

    GlobalShortcut {
        id: doorsShortcut
        name: "toggle-doors"
        description: "Peek neighbor workspaces in Bowerbird bar"
    }

    Binding {
        target: ShellState
        property: "doorsHeld"
        value: doorsShortcut.pressed && !ShellState.locked
    }

    GlobalShortcut {
        name: "compact-workspaces"
        description: "Compact workspaces on the focused monitor"
        onPressed: if (!ShellState.locked) Workspaces.compactMonitor("")
    }

    GlobalShortcut {
        name: "toggle-launcher"
        description: "Toggle Bowerbird command launcher"
        onPressed: if (!ShellState.locked) ShellState.toggleLauncher()
    }

    GlobalShortcut {
        name: "toggle-audio"
        description: "Toggle Bowerbird audio volume overlay"
        onPressed: if (!ShellState.locked) ShellState.toggleAudio()
    }

    GlobalShortcut {
        name: "toggle-output"
        description: "Toggle default audio output device (headphones / speakers)"
        onPressed: if (!ShellState.locked) Audio.toggleOutput()
    }

    GlobalShortcut {
        name: "toggle-mic-mute"
        description: "Toggle default microphone mute"
        onPressed: if (!ShellState.locked) Audio.toggleSourceMute()
    }

    GlobalShortcut {
        name: "toggle-sink-fx"
        description: "Toggle Klang DSP bypass on default output"
        onPressed: if (!ShellState.locked) Audio.toggleSinkFx()
    }

    GlobalShortcut {
        name: "toggle-source-fx"
        description: "Toggle Klang DSP bypass on default microphone"
        onPressed: if (!ShellState.locked) Audio.toggleSourceFx()
    }

    GlobalShortcut {
        name: "cycle-klang-profile"
        description: "Cycle Klang audio profile"
        onPressed: if (!ShellState.locked) Klang.cycleProfile(1)
    }

    GlobalShortcut {
        name: "toggle-network"
        description: "Toggle Bowerbird Wi-Fi, Bluetooth & VPN overlay"
        onPressed: if (!ShellState.locked) ShellState.toggleNetwork("auto")
    }

    GlobalShortcut {
        name: "toggle-wifi"
        description: "Toggle Bowerbird Wi-Fi overlay"
        onPressed: if (!ShellState.locked) ShellState.toggleNetwork("wifi")
    }

    GlobalShortcut {
        name: "toggle-bluetooth"
        description: "Toggle Bowerbird Bluetooth overlay"
        onPressed: if (!ShellState.locked) ShellState.toggleNetwork("bluetooth")
    }

    GlobalShortcut {
        name: "lock-screen"
        description: "Lock session with Bowerbird lock screen"
        onPressed: if (Config.modules.lock) ShellState.lock(false)
    }

    GlobalShortcut {
        name: "toggle-input-method"
        description: "Toggle between Swedish and Japanese input"
        onPressed: if (!ShellState.locked) KeyboardLayout.toggle()
    }

    GlobalShortcut {
        name: "toggle-kiwi"
        description: "Toggle Kiwi adaptive highlight guard"
        onPressed: if (!ShellState.locked) Kiwi.toggle(true)
    }

    GlobalShortcut {
        name: "toggle-kiwi-overlay"
        description: "Toggle Kiwi tuning overlay"
        onPressed: if (!ShellState.locked) ShellState.toggleKiwi()
    }

    GlobalShortcut {
        name: "cycle-kiwi-preset"
        description: "Cycle Kiwi presets (Gaming / Balanced / Heavy)"
        onPressed: if (!ShellState.locked) Kiwi.cyclePreset(1, true)
    }

    GlobalShortcut {
        name: "kiwi-ceiling-up"
        description: "Raise Kiwi highlight brightness ceiling"
        onPressed: if (!ShellState.locked) Kiwi.adjustCeiling(Config.kiwi.step, true)
    }

    GlobalShortcut {
        name: "kiwi-ceiling-down"
        description: "Lower Kiwi highlight brightness ceiling"
        onPressed: if (!ShellState.locked) Kiwi.adjustCeiling(-Config.kiwi.step, true)
    }

    GlobalShortcut {
        name: "toggle-kiwi-flash"
        description: "Toggle Kiwi flashbang protection"
        onPressed: if (!ShellState.locked) Kiwi.toggleFlash(true)
    }

    GlobalShortcut {
        name: "toggle-notifications"
        description: "Toggle Bowerbird sidebar & notifications"
        onPressed: if (!ShellState.locked) ShellState.toggleNotifications()
    }

    GlobalShortcut {
        name: "toggle-sidebar"
        description: "Toggle Bowerbird right sidebar"
        onPressed: if (!ShellState.locked) ShellState.toggleNotifications()
    }

    GlobalShortcut {
        name: "toggle-dnd"
        description: "Toggle Bowerbird Do Not Disturb mode"
        onPressed: if (!ShellState.locked) Notifications.toggleDnd()
    }

    GlobalShortcut {
        name: "toggle-notification-blur"
        description: "Toggle notification streaming privacy blur"
        onPressed: if (!ShellState.locked) Notifications.toggleManualBlur()
    }

    GlobalShortcut {
        name: "dismiss-notifications"
        description: "Dismiss visible notification popups"
        onPressed: if (!ShellState.locked) Notifications.dismissAllPopups()
    }

    GlobalShortcut {
        name: "toggle-stream-shield"
        description: "Toggle manual Stream Shield window protection"
        onPressed: if (!ShellState.locked) StreamShield.toggleManualArmed()
    }

    GlobalShortcut {
        name: "toggle-yaku-sheet"
        description: "Toggle Riichi Mahjong yaku cheat sheet"
        onPressed: if (!ShellState.locked) ShellState.toggleYakuSheet()
    }

    GlobalShortcut {
        name: "toggle-caffeine"
        description: "Toggle Keep Awake (idle inhibitor)"
        onPressed: if (!ShellState.locked) ShellState.toggleCaffeine()
    }

    GlobalShortcut {
        name: "toggle-clipboard"
        description: "Open Bowerbird clipboard history"
        onPressed: if (!ShellState.locked && Config.modules.clipboard) ShellState.openLauncherWithPrefix("c ")
    }

    GlobalShortcut {
        name: "toggle-timers"
        description: "Open Bowerbird timers in launcher"
        onPressed: if (!ShellState.locked && Config.modules.timers) ShellState.openLauncherWithPrefix("t ")
    }

    GlobalShortcut {
        name: "toggle-emoji"
        description: "Open Bowerbird Emoji & Nerd Font picker"
        onPressed: if (!ShellState.locked && Config.modules.emoji) ShellState.openLauncherWithPrefix("e ")
    }

    IpcHandler {
        target: "bowerbird"

        function compact(): void {
            if (!ShellState.locked)
                Workspaces.compactMonitor("");
        }

        function toggleLauncher(): void {
            if (!ShellState.locked)
                ShellState.toggleLauncher();
        }

        function toggleAudio(): void {
            if (!ShellState.locked)
                ShellState.toggleAudio();
        }

        function toggleNetwork(tab: string): void {
            if (!ShellState.locked)
                ShellState.toggleNetwork(tab || "auto");
        }

        function toggleWifi(): void {
            if (!ShellState.locked)
                Network.toggleWifi();
        }

        function toggleBluetooth(): void {
            if (!ShellState.locked)
                Network.toggleBluetooth();
        }

        function toggleVpn(): void {
            if (!ShellState.locked)
                Network.togglePrimaryVpn();
        }

        function reloadConfig(): void {
            Config.reload();
        }

        function dismissBedtime(): void {
            Bedtime.dismissTonight();
        }

        function snoozeBedtime(): void {
            Bedtime.snooze();
        }

        function reenableBedtime(): void {
            Bedtime.reenableTonight();
        }

        function nudgeBedtime(): void {
            Bedtime.triggerNudge();
        }

        function privacyStatus(): string {
            return JSON.stringify({
                anyActive: Privacy.anyActive,
                mic: Privacy.micApps,
                micMuted: Privacy.micMuted,
                screen: Privacy.screenApps,
                camera: Privacy.cameraApps,
                audioCapture: Privacy.audioCaptureApps,
                remoteDesktop: Privacy.remoteDesktopApps,
                historyCount: Privacy.historyCount
            });
        }

        function privacyHistory(): string {
            return Privacy.historyJson();
        }

        function clearPrivacyHistory(): void {
            Privacy.clearHistory();
        }

        function openPrivacyHistory(): void {
            ShellState.openPrivacyHistory();
        }

        function toggleMicMute(): void {
            if (!ShellState.locked)
                Privacy.toggleMicMute();
        }

        function audioStatus(): string {
            return JSON.stringify({
                klangReady: Audio.klangReady,
                klangProfile: Klang.activeProfile,
                klangProfiles: Klang.profiles.map(p => ({ name: p.name, active: !!p.active })),
                sink: Audio.sinkName,
                sinkPercent: Audio.sinkPercent,
                sinkMuted: Audio.sinkMuted,
                sinkHasFx: Audio.sinkHasFx,
                sinkFxActive: Audio.sinkFxActive,
                sinks: Audio.sinks.map(n => Audio.displayName(n, "")),
                source: Audio.sourceName,
                sourcePercent: Audio.sourcePercent,
                sourceMuted: Audio.sourceMuted,
                sourceHasFx: Audio.sourceHasFx,
                sourceFxActive: Audio.sourceFxActive,
                sources: Audio.sources.map(n => Audio.displayName(n, "")),
                streams: Audio.playbackStreams.map(n => ({
                    id: n.id,
                    app: Audio.streamAppName(n),
                    subtitle: Audio.streamSubtitle(n),
                    icon: Audio.streamIcon(n),
                    percent: Audio.streamPercent(n),
                    muted: Audio.streamMuted(n),
                    sink: Audio.streamSinkName(n)
                }))
            });
        }

        function toggleOutput(): void {
            if (!ShellState.locked)
                Audio.toggleOutput();
        }

        function toggleSinkFx(): void {
            if (!ShellState.locked)
                Audio.toggleSinkFx();
        }

        function toggleSourceFx(): void {
            if (!ShellState.locked)
                Audio.toggleSourceFx();
        }

        function setKlangProfile(name: string): void {
            if (!ShellState.locked)
                Klang.loadProfile(name);
        }

        function cycleKlangProfile(): void {
            if (!ShellState.locked)
                Klang.cycleProfile(1);
        }

        function klangStatus(): string {
            return Klang.statusJson();
        }

        function testBatteryAlert(device: string, tier: string): void {
            if (!ShellState.locked)
                Power.triggerTestAlert(device, tier);
        }

        function dismissBatteryAlert(): void {
            if (!ShellState.locked)
                Power.dismissAlert();
        }

        function cyclePowerProfile(): void {
            Power.cyclePowerProfile(1);
        }

        function setPowerProfile(name: string): void {
            Power.setPowerProfileByName(name);
        }

        function toggleCaffeine(): void {
            if (!ShellState.locked)
                ShellState.toggleCaffeine();
        }

        function toggleClipboard(): void {
            if (!ShellState.locked && Config.modules.clipboard)
                ShellState.openLauncherWithPrefix("c ");
        }

        function toggleTimers(): void {
            if (!ShellState.locked && Config.modules.timers)
                ShellState.openLauncherWithPrefix("t ");
        }

        function toggleEmoji(): void {
            if (!ShellState.locked && Config.modules.emoji)
                ShellState.openLauncherWithPrefix("e ");
        }

        function startTimer(spec: string): void {
            if (!ShellState.locked && Config.modules.timers)
                Timers.startFromQuery(spec);
        }

        function cancelTimers(): void {
            if (!ShellState.locked)
                Timers.cancelAll();
        }

        function toggleInputMethod(): void {
            if (!ShellState.locked)
                KeyboardLayout.toggle();
        }

        function setJapanese(): void {
            if (!ShellState.locked)
                KeyboardLayout.setJapanese();
        }

        function setSwedish(): void {
            if (!ShellState.locked)
                KeyboardLayout.setSwedish();
        }

        function inputMethodStatus(): string {
            return JSON.stringify({
                available: KeyboardLayout.available,
                currentId: KeyboardLayout.currentId,
                isJapanese: KeyboardLayout.isJapanese,
                label: KeyboardLayout.fullLabel
            });
        }

        function toggleKiwi(): void {
            Kiwi.toggle(true);
        }

        function toggleKiwiOverlay(): void {
            if (!ShellState.locked)
                ShellState.toggleKiwi();
        }

        function cycleKiwiPreset(): void {
            Kiwi.cyclePreset(1, true);
        }

        function setKiwiPreset(name: string): void {
            Kiwi.setPreset(name, true);
        }

        function adjustKiwiCeiling(delta: real): void {
            Kiwi.adjustCeiling(delta, true);
        }

        function toggleKiwiFlash(): void {
            Kiwi.toggleFlash(true);
        }

        function kiwiStatus(): string {
            return Kiwi.statusJson();
        }

        function toggleNotifications(): void {
            if (!ShellState.locked)
                ShellState.toggleNotifications();
        }

        function toggleSidebar(): void {
            if (!ShellState.locked)
                ShellState.toggleNotifications();
        }

        function toggleDnd(): void {
            Notifications.toggleDnd();
        }

        function setDnd(enabled: bool): void {
            Notifications.setDnd(enabled);
        }

        function toggleNotificationBlur(): void {
            Notifications.toggleManualBlur();
        }

        function setNotificationBlur(enabled: bool): void {
            Notifications.setManualBlur(enabled);
        }

        function dismissPopups(): void {
            if (!ShellState.locked)
                Notifications.dismissAllPopups();
        }

        function clearNotifications(): void {
            if (!ShellState.locked)
                Notifications.clearAll();
        }

        function testNotification(app: string, summary: string, body: string, urgency: string): void {
            if (!ShellState.locked)
                Notifications.sendTestNotification(app, summary, body, urgency);
        }

        function notificationsStatus(): string {
            return Notifications.statusJson();
        }

        function toggleStreamShield(): void {
            StreamShield.toggleManualArmed();
        }

        function setStreamShield(armed: bool): void {
            StreamShield.setManualArmed(armed);
        }

        function toggleStreamShieldMonitor(monitor: string): void {
            StreamShield.toggleMonitor(monitor);
        }

        function clearStreamShieldMonitors(): void {
            StreamShield.clearPinnedMonitors();
        }

        function streamShieldStatus(): string {
            return StreamShield.statusJson();
        }

        function toggleYakuSheet(): void {
            if (!ShellState.locked)
                ShellState.toggleYakuSheet();
        }

        function popOutYakuSheet(): void {
            if (!ShellState.locked)
                ShellState.popOutYakuSheet();
        }

        function lock(): string {
            if (!Config.modules.lock)
                return "disabled";
            ShellState.lock(false);
            return "ok";
        }

        function lockGrace(): string {
            if (!Config.modules.lock)
                return "disabled";
            ShellState.lock(true);
            return "ok";
        }

        function lockStatus(): string {
            return JSON.stringify({
                enabled: Config.modules.lock,
                locked: ShellState.locked,
                secure: ShellState.lockSecure,
                grace: ShellState.lockWithGrace
            });
        }
    }

    LazyLoader {
        active: Config.modules.bar
        BarModule {}
    }

    LazyLoader {
        active: Config.modules.bedtime
        BedtimeModule {}
    }

    LazyLoader {
        active: Config.modules.launcher
        LauncherModule {}
    }

    LazyLoader {
        active: Config.modules.lock
        LockModule {}
    }

    LazyLoader {
        active: Config.modules.notifications
        NotificationsModule {}
    }

    LazyLoader {
        active: Config.modules.osd
        OsdModule {}
    }
}
