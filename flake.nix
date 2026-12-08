{
  description = "Bird make pretty shell";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
  };

  outputs =
    {
      self,
      nixpkgs,
    }:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems =
        fn: nixpkgs.lib.genAttrs supportedSystems (system: fn nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAllSystems (pkgs: rec {
        bowerbird = pkgs.callPackage ./nix { };
        default = bowerbird;
      });

      checks = forAllSystems (pkgs: {
        bowerbird = self.packages.${pkgs.stdenv.hostPlatform.system}.bowerbird;
      });

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShellNoCC {
          packages = [
            pkgs.quickshell
            pkgs.headsetcontrol
            pkgs.qt6.qtdeclarative
            pkgs.nixfmt
          ];

          shellHook = ''
            echo "------------------------------------------------"
            echo "Bowerbird Quickshell Development Environment"
            echo "Run: qsr (qs -p src)"
            echo "------------------------------------------------"

            export QS_DEBUG=1
            alias qsr="qs -p src"
          '';
        };
      });

      homeManagerModules.default = import ./nix/home-manager.nix self;
    };
}
