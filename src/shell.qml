import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config
import qs.services
import qs.modules.bar
import qs.modules.bedtime
import qs.modules.launcher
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
        value: doorsShortcut.pressed
    }

    GlobalShortcut {
        name: "compact-workspaces"
        description: "Compact workspaces on the focused monitor"
        onPressed: Workspaces.compactMonitor("")
    }

    GlobalShortcut {
        name: "toggle-launcher"
        description: "Toggle Bowerbird command launcher"
        onPressed: ShellState.toggleLauncher()
    }

    GlobalShortcut {
        name: "toggle-audio"
        description: "Toggle Bowerbird audio volume overlay"
        onPressed: ShellState.toggleAudio()
    }

    GlobalShortcut {
        name: "toggle-network"
        description: "Toggle Bowerbird Wi-Fi, Bluetooth & VPN overlay"
        onPressed: ShellState.toggleNetwork("auto")
    }

    GlobalShortcut {
        name: "toggle-wifi"
        description: "Toggle Bowerbird Wi-Fi overlay"
        onPressed: ShellState.toggleNetwork("wifi")
    }

    GlobalShortcut {
        name: "toggle-bluetooth"
        description: "Toggle Bowerbird Bluetooth overlay"
        onPressed: ShellState.toggleNetwork("bluetooth")
    }

    GlobalShortcut {
        name: "toggle-input-method"
        description: "Toggle between Swedish and Japanese input"
        onPressed: KeyboardLayout.toggle()
    }

    GlobalShortcut {
        name: "toggle-kiwi"
        description: "Toggle Kiwi adaptive highlight guard"
        onPressed: Kiwi.toggle(true)
    }

    GlobalShortcut {
        name: "toggle-kiwi-overlay"
        description: "Toggle Kiwi tuning overlay"
        onPressed: ShellState.toggleKiwi()
    }

    GlobalShortcut {
        name: "cycle-kiwi-preset"
        description: "Cycle Kiwi presets (Gaming / Balanced / Heavy)"
        onPressed: Kiwi.cyclePreset(1, true)
    }

    GlobalShortcut {
        name: "kiwi-ceiling-up"
        description: "Raise Kiwi highlight brightness ceiling"
        onPressed: Kiwi.adjustCeiling(Config.kiwi.step, true)
    }

    GlobalShortcut {
        name: "kiwi-ceiling-down"
        description: "Lower Kiwi highlight brightness ceiling"
        onPressed: Kiwi.adjustCeiling(-Config.kiwi.step, true)
    }

    GlobalShortcut {
        name: "toggle-kiwi-flash"
        description: "Toggle Kiwi flashbang protection"
        onPressed: Kiwi.toggleFlash(true)
    }

    GlobalShortcut {
        name: "toggle-notifications"
        description: "Toggle Bowerbird sidebar & notifications"
        onPressed: ShellState.toggleNotifications()
    }

    GlobalShortcut {
        name: "toggle-sidebar"
        description: "Toggle Bowerbird right sidebar"
        onPressed: ShellState.toggleNotifications()
    }

    GlobalShortcut {
        name: "toggle-dnd"
        description: "Toggle Bowerbird Do Not Disturb mode"
        onPressed: Notifications.toggleDnd()
    }

    GlobalShortcut {
        name: "toggle-notification-blur"
        description: "Toggle notification streaming privacy blur"
        onPressed: Notifications.toggleManualBlur()
    }

    GlobalShortcut {
        name: "dismiss-notifications"
        description: "Dismiss visible notification popups"
        onPressed: Notifications.dismissAllPopups()
    }

    GlobalShortcut {
        name: "toggle-stream-shield"
        description: "Toggle manual Stream Shield window protection"
        onPressed: StreamShield.toggleManualArmed()
    }

    GlobalShortcut {
        name: "toggle-yaku-sheet"
        description: "Toggle Riichi Mahjong yaku cheat sheet"
        onPressed: ShellState.toggleYakuSheet()
    }

    IpcHandler {
        target: "bowerbird"

        function compact(): void {
            Workspaces.compactMonitor("");
        }

        function toggleLauncher(): void {
            ShellState.toggleLauncher();
        }

        function toggleAudio(): void {
            ShellState.toggleAudio();
        }

        function toggleNetwork(tab: string): void {
            ShellState.toggleNetwork(tab || "auto");
        }

        function toggleWifi(): void {
            Network.toggleWifi();
        }

        function toggleBluetooth(): void {
            Network.toggleBluetooth();
        }

        function toggleVpn(): void {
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
                remoteDesktop: Privacy.remoteDesktopApps
            });
        }

        function toggleMicMute(): void {
            Privacy.toggleMicMute();
        }

        function audioStatus(): string {
            return JSON.stringify({
                sink: Audio.sinkName,
                sinkPercent: Audio.sinkPercent,
                sinkMuted: Audio.sinkMuted,
                sinks: Audio.sinks.map(n => Audio.displayName(n, "")),
                source: Audio.sourceName,
                sourcePercent: Audio.sourcePercent,
                sourceMuted: Audio.sourceMuted,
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

        function testBatteryAlert(device: string, tier: string): void {
            Power.triggerTestAlert(device, tier);
        }

        function dismissBatteryAlert(): void {
            Power.dismissAlert();
        }

        function cyclePowerProfile(): void {
            Power.cyclePowerProfile(1);
        }

        function setPowerProfile(name: string): void {
            Power.setPowerProfileByName(name);
        }

        function toggleInputMethod(): void {
            KeyboardLayout.toggle();
        }

        function setJapanese(): void {
            KeyboardLayout.setJapanese();
        }

        function setSwedish(): void {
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
            ShellState.toggleNotifications();
        }

        function toggleSidebar(): void {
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
            Notifications.dismissAllPopups();
        }

        function clearNotifications(): void {
            Notifications.clearAll();
        }

        function testNotification(app: string, summary: string, body: string, urgency: string): void {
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
            ShellState.toggleYakuSheet();
        }

        function popOutYakuSheet(): void {
            ShellState.popOutYakuSheet();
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
        active: Config.modules.notifications
        NotificationsModule {}
    }

    LazyLoader {
        active: Config.modules.osd
        OsdModule {}
    }
}
