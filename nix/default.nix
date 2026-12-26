{
  lib,
  stdenvNoCC,
  makeWrapper,
  runtimeShell,
  coreutils,
  jq,
  quickshell,
  headsetcontrol ? null,
  brightnessctl ? null,
  cliphist ? null,
  wl-clipboard ? null,
  enableHeadset ? true,
  enableBrightness ? false,
  enableClipboard ? false,
}:

let
  runtimeDeps =
    [ jq ]
    ++ lib.optional (enableHeadset && headsetcontrol != null) headsetcontrol
    ++ lib.optional (enableBrightness && brightnessctl != null) brightnessctl
    ++ lib.optionals (enableClipboard && cliphist != null) [ cliphist ]
    ++ lib.optionals (enableClipboard && wl-clipboard != null) [ wl-clipboard ];
in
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
      ${lib.optionalString (runtimeDeps != [ ]) "--prefix PATH : ${lib.makeBinPath runtimeDeps}"}

    cat > $out/bin/bowerbird-lock <<EOF
#!${runtimeShell}
METHOD="lock"
if [ "\$1" = "--grace" ]; then
  METHOD="lockGrace"
fi

RESP="\$($out/bin/bowerbird ipc call bowerbird "\$METHOD" 2>/dev/null || true)"
if [ "\$RESP" = "ok" ]; then
  # Wait briefly for compositor ext-session-lock-v1 confirmation so suspend won't race ahead.
  # Fail closed: if secure lock isn't confirmed before timeout, fall through to hyprlock/exit 1.
  i=0
  while [ "\$i" -lt 30 ]; do
    STATUS="\$($out/bin/bowerbird ipc call bowerbird lockStatus 2>/dev/null || true)"
    case "\$STATUS" in
      *'"secure":true'*) exit 0 ;;
    esac
    ${coreutils}/bin/sleep 0.05
    i=\$((i + 1))
  done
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
