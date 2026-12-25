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

    cat > $out/bin/bowerbird-lock <<EOF
#!/usr/bin/env sh
METHOD="lock"
if [ "\$1" = "--grace" ]; then
  METHOD="lockGrace"
fi

if $out/bin/bowerbird ipc call bowerbird "\$METHOD" >/dev/null 2>&1; then
  exit 0
fi

if command -v hyprlock >/dev/null 2>&1; then
  exec hyprlock
fi

exit 1
EOF
    chmod +x $out/bin/bowerbird-lock

    runHook postInstall
  '';

  meta = {
    description = "Bird make pretty shell";
    license = lib.licenses.mit;
    mainProgram = "bowerbird";
    platforms = lib.platforms.linux;
  };
}
