{
  lib,
  stdenvNoCC,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  ripgrep,
  writableTmpDirAsHomeHook,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "opencode";
  version = "2.5.1";

  src = fetchurl {
    url = "https://github.com/anomalyco/opencode/releases/download/v${finalAttrs.version}/opencode-linux-x64-baseline.tar.gz";
    hash = "sha256-RPufs95hHJjqQqH1tfwBaVIET2mvr9OSuG+Ge2QpHe8=";
  };

  nativeBuildInputs = [autoPatchelfHook makeWrapper];
  dontUnpack = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/bin"
    tar -xzf "$src" -C "$out/bin" opencode
    wrapProgram "$out/bin/opencode" \
      --set OPENCODE_DISABLE_AUTOUPDATE 1 \
      --suffix PATH : ${lib.makeBinPath [ripgrep]}
    runHook postInstall
  '';

  nativeInstallCheckInputs = [writableTmpDirAsHomeHook];
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    test "$("$out/bin/opencode" --version)" = "opencode v${finalAttrs.version}"
    runHook postInstallCheck
  '';

  meta = with lib; {
    description = "OpenCode terminal coding agent";
    homepage = "https://opencode.ai/";
    license = licenses.mit;
    mainProgram = "opencode";
    platforms = ["x86_64-linux"];
    sourceProvenance = with sourceTypes; [binaryNativeCode];
  };
})
