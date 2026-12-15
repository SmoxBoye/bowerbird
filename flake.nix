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
        kiwi = pkgs.callPackage ./nix/kiwi.nix { };
        bowerbird-kiwi = kiwi;
        default = bowerbird;
      });

      checks = forAllSystems (pkgs: {
        bowerbird = self.packages.${pkgs.stdenv.hostPlatform.system}.bowerbird;
        kiwi = self.packages.${pkgs.stdenv.hostPlatform.system}.kiwi;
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

        kiwi = pkgs.mkShell.override { stdenv = pkgs.hyprland.stdenv; } {
          nativeBuildInputs = [
            pkgs.cmake
            pkgs.ninja
            pkgs.pkg-config
          ];
          buildInputs = [
            pkgs.hyprland
            pkgs.hyprland.dev
          ] ++ pkgs.hyprland.buildInputs;

          shellHook = ''
            echo "------------------------------------------------"
            echo "Bowerbird Kiwi Plugin Development Environment"
            echo "Build: cmake -S plugin -B plugin/build -G Ninja && cmake --build plugin/build"
            echo "Load:  hyprctl plugin load \$PWD/plugin/build/libbowerbird-kiwi.so"
            echo "------------------------------------------------"
          '';
        };
      });

      homeManagerModules.default = import ./nix/home-manager.nix self;
    };
}
