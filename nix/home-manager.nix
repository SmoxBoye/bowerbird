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
in
{
  options.programs.bowerbird = with lib; {
    enable = mkEnableOption "Bird make pretty shell";

    package = mkOption {
      type = types.package;
      default = self.packages.${system}.default;
      description = "The bowerbird package to use.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];
  };
}
