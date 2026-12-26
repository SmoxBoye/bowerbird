self:
{
  config,
  pkgs,
  lib,
  ...
}:
let
  inherit (pkgs.stdenv.hostPlatform) system;
  cfg = config.programs.bowerbird;
  jsonFormat = pkgs.formats.json { };

  effectivePackage =
    if cfg.package ? override then
      cfg.package.override {
        enableHeadset = cfg.features.headset.enable;
        enableBrightness = cfg.features.brightness.enable;
        enableClipboard = cfg.features.clipboard.enable;
      }
    else
      cfg.package;

  featureSettings = {
    bar = {
      showNetwork = cfg.features.network.enable;
    };
    stats = {
      showHeadsetBattery = cfg.features.headset.enable;
    };
    modules = {
      clipboard = cfg.features.clipboard.enable;
      timers = cfg.features.timers.enable;
      emoji = cfg.features.emoji.enable;
    };
  };

  mergedSettings = lib.recursiveUpdate featureSettings cfg.settings;

  clipboardStoreScript = pkgs.writeShellScript "bowerbird-clipboard-store" ''
    if [ -n "''${XDG_RUNTIME_DIR:-}" ] && [ -f "$XDG_RUNTIME_DIR/bowerbird-clipboard-paused" ]; then
      exit 0
    fi
    # Skip password manager secrets (KeePassXC, Bitwarden, 1Password, etc.) — fail closed if listing fails
    mime_types="$(${pkgs.wl-clipboard}/bin/wl-paste --list-types 2>/dev/null)" || exit 0
    if printf '%s\n' "$mime_types" | ${pkgs.gnugrep}/bin/grep -qiE 'x-kde-passwordManagerHint|password|secret|sensitive'; then
      exit 0
    fi
    exec ${pkgs.cliphist}/bin/cliphist store
  '';
in
{
  options.programs.bowerbird = {
    enable = lib.mkEnableOption "Bowerbird desktop shell";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${system}.default;
      description = "The bowerbird package to use.";
    };

    systemd.enable = lib.mkEnableOption "Bowerbird systemd user service";

    features = {
      headset.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Wrap headsetcontrol and enable headset battery polling/display.";
      };

      brightness.enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Wrap brightnessctl for laptop backlight OSD and PowerPopup slider.";
      };

      clipboard.enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Install cliphist + wl-clipboard, run clipboard watcher service, and enable launcher clipboard history (c / clip).";
      };

      network.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Show the Wi-Fi / Ethernet / Bluetooth / VPN bar pill.";
      };

      timers.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable launcher timers (t / timer) and bar countdown pill.";
      };

      emoji.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable launcher Emoji & Nerd Font picker (e / em).";
      };
    };

    settings = lib.mkOption {
      type = jsonFormat.type;
      default = { };
      example = lib.literalExpression ''
        {
          theme.accent = "#7aa2f7";
          bar.clockFormat = "ddd dd MMM  HH:mm";
          stats.showMouseBattery = true;
        }
      '';
      description = "Configuration written to ~/.config/bowerbird/config.json (overrides feature defaults).";
    };

    kiwi = {
      enable = lib.mkEnableOption "Kiwi adaptive highlight & flashbang guard Hyprland plugin";

      hyprlandPackage = lib.mkOption {
        type = lib.types.package;
        default =
          if (config.wayland.windowManager.hyprland.package or null) != null then
            config.wayland.windowManager.hyprland.package
          else
            pkgs.hyprland;
        defaultText = lib.literalExpression "config.wayland.windowManager.hyprland.package or pkgs.hyprland";
        description = "Hyprland package to compile Kiwi against so the plugin ABI always matches.";
      };

      package = lib.mkOption {
        type = lib.types.package;
        default = pkgs.callPackage ./kiwi.nix {
          hyprland = cfg.kiwi.hyprlandPackage;
        };
        defaultText = lib.literalExpression "pkgs.callPackage ./kiwi.nix { hyprland = cfg.kiwi.hyprlandPackage; }";
        description = "The bowerbird-kiwi Hyprland plugin package to load.";
      };

      settings = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.oneOf [
            lib.types.bool
            lib.types.int
            lib.types.float
            lib.types.str
          ]
        );
        default = { };
        example = lib.literalExpression ''
          {
            enabled = false;
            preset = "balanced";
            flash_enabled = true;
            flash_strength = 0.75;
          }
        '';
        description = "Hyprland plugin:kiwi configuration values.";
      };
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      home.packages =
        [ effectivePackage ]
        ++ lib.optionals cfg.features.clipboard.enable [
          pkgs.cliphist
          pkgs.wl-clipboard
        ];

      xdg.configFile."bowerbird/config.json".source =
        jsonFormat.generate "bowerbird-config.json" mergedSettings;

      systemd.user.services.bowerbird = lib.mkIf cfg.systemd.enable {
        Unit = {
          Description = "Bowerbird desktop shell";
          PartOf = [ "graphical-session.target" ];
          After = [ "graphical-session.target" ];
        };
        Service = {
          ExecStart = lib.getExe effectivePackage;
          # Only stop bowerbird itself on stop/restart so apps or hyprshutdown
          # spawned from the launcher are never killed by cgroup teardown.
          KillMode = "process";
          Restart = "on-failure";
          RestartSec = 2;
        };
        Install = {
          WantedBy = [ "graphical-session.target" ];
        };
      };

      systemd.user.services.bowerbird-clipboard-text = lib.mkIf cfg.features.clipboard.enable {
        Unit = {
          Description = "Bowerbird clipboard history watcher (text)";
          PartOf = [ "graphical-session.target" ];
          After = [ "graphical-session.target" ];
        };
        Service = {
          ExecStart = "${pkgs.wl-clipboard}/bin/wl-paste --type text --watch ${clipboardStoreScript}";
          UMask = "0077";
          Restart = "on-failure";
          RestartSec = 2;
        };
        Install = {
          WantedBy = [ "graphical-session.target" ];
        };
      };

      systemd.user.services.bowerbird-clipboard-image = lib.mkIf cfg.features.clipboard.enable {
        Unit = {
          Description = "Bowerbird clipboard history watcher (images)";
          PartOf = [ "graphical-session.target" ];
          After = [ "graphical-session.target" ];
        };
        Service = {
          ExecStart = "${pkgs.wl-clipboard}/bin/wl-paste --type image --watch ${clipboardStoreScript}";
          UMask = "0077";
          Restart = "on-failure";
          RestartSec = 2;
        };
        Install = {
          WantedBy = [ "graphical-session.target" ];
        };
      };
    })

    (lib.mkIf cfg.kiwi.enable (
      let
        isLua = (config.wayland.windowManager.hyprland.configType or "hyprlang") == "lua";
      in
      {
        wayland.windowManager.hyprland.plugins = [ cfg.kiwi.package ];
        wayland.windowManager.hyprland.settings = lib.mkIf (cfg.kiwi.settings != { }) (
          if isLua then
            {
              config.plugin.kiwi = cfg.kiwi.settings;
            }
          else
            {
              "plugin:kiwi" = cfg.kiwi.settings;
            }
        );
      }
    ))
  ];
}
