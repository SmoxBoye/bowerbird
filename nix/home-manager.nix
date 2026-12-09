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
  };

  config = lib.mkIf cfg.enable {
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
  };
}
