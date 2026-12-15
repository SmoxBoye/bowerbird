{
  lib,
  cmake,
  ninja,
  pkg-config,
  hyprland,
}:

hyprland.stdenv.mkDerivation {
  pname = "bowerbird-kiwi";
  version = "0.1.0";

  src = lib.fileset.toSource {
    root = ./..;
    fileset = ./../plugin;
  };

  sourceRoot = "source/plugin";

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
  ];

  buildInputs = [
    hyprland
    hyprland.dev
  ] ++ hyprland.buildInputs;

  meta = {
    description = "Kiwi — adaptive multi-scale highlight & flashbang guard Hyprland plugin for Bowerbird";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
}
