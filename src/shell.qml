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
        name: "toggle-input-method"
        description: "Toggle between Swedish and Japanese input"
        onPressed: KeyboardLayout.toggle()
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
