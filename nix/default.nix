{
  lib,
  stdenvNoCC,
  makeWrapper,
  quickshell,
  headsetcontrol,
}:

stdenvNoCC.mkDerivation {
  pname = "bowerbird";
  version = "0.2.0";

  src = lib.fileset.toSource {
    root = ./..;
    fileset = ./../src;
  };

  nativeBuildInputs = [ makeWrapper ];

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/bowerbird $out/bin
    cp -r src/. $out/share/bowerbird/

    makeWrapper ${quickshell}/bin/qs $out/bin/bowerbird \
      --add-flags "-p $out/share/bowerbird" \
      --prefix PATH : ${lib.makeBinPath [ headsetcontrol ]}

    runHook postInstall
  '';

  meta = {
    description = "Bird make pretty shell";
    license = lib.licenses.mit;
    mainProgram = "bowerbird";
    platforms = lib.platforms.linux;
  };
}
