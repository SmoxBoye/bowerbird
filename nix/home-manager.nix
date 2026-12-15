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
      description = "Configuration written to ~/.config/bowerbird/config.json.";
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
      home.packages = [ cfg.package ];

      xdg.configFile."bowerbird/config.json" = lib.mkIf (cfg.settings != { }) {
        source = jsonFormat.generate "bowerbird-config.json" cfg.settings;
      };

      systemd.user.services.bowerbird = lib.mkIf cfg.systemd.enable {
        Unit = {
          Description = "Bowerbird desktop shell";
          PartOf = [ "graphical-session.target" ];
          After = [ "graphical-session.target" ];
        };
        Service = {
          ExecStart = lib.getExe cfg.package;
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
