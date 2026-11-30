{lib, ...}: {
  imports = [
    ../bannerlord-speech
  ];

  options.system_manifest.bannerlord = {
    enable = lib.mkEnableOption "Bannerlord AI tooling";
    speech.enable = lib.mkEnableOption "local Bannerlord speech";
  };
}
