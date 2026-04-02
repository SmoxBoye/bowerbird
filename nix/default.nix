{
  lib,
  stdenvNoCC,
  makeWrapper,
  quickshell,
  bash,
}:

stdenvNoCC.mkDerivation {
  pname = "bowerbird";
  version = "0.1.0";
  src = ./..;

  nativeBuildInputs = [ makeWrapper ];

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/quickshell/plugins/bowerbird $out/bin

    cp shell.qml $out/share/quickshell/plugins/bowerbird/

    makeWrapper ${quickshell}/bin/qs $out/bin/bowerbird \
      --add-flags "-p $out/share/quickshell/plugins/bowerbird" \

    runHook postInstall
  '';

  meta = {
    description = "Bird make pretty shell";
    license = lib.licenses.mit;
    mainProgram = "bowerbird";
  };
}
