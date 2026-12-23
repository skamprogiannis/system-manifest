{
  config,
  pkgs,
  lib,
  ...
}: let
  runtime = pkgs.callPackage ./package.nix {};
  desktopDictation = pkgs.writeShellApplication {
    name = "desktop-dictation";
    runtimeInputs = [pkgs.libnotify pkgs.systemd pkgs.wl-clipboard];
    text = ''
      exec ${pkgs.python3}/bin/python3 ${./client.py} "$@"
    '';
  };
  lua = lib.generators.mkLuaInline;
  command = value: lua "hl.dsp.exec_cmd(${builtins.toJSON value})";
  bind = key: dispatcher: options: {
    _args = [key dispatcher options];
  };
  shortcut = lua ''mod .. " + t"'';
in {
  options.system_manifest.desktopDictation.enable = lib.mkEnableOption "local desktop dictation";

  config = lib.mkIf config.system_manifest.desktopDictation.enable {
    home.packages = [desktopDictation];

    systemd.user.services.desktop-dictation = {
      Unit = {
        Description = "Private on-demand desktop dictation";
      };
      Service = {
        Type = "simple";
        ExecStart = "${runtime}/bin/desktop-dictation-service --port 11437 --runtime-dir %t/desktop-dictation";
        RuntimeDirectory = "desktop-dictation";
        RuntimeDirectoryMode = "0700";
        UMask = "0077";
        MemoryHigh = "700M";
        MemoryMax = "1G";
        # Transcription runs for seconds while the user waits, so it keeps the
        # default CPU weight instead of yielding to background load.
        KillMode = "control-group";
        TimeoutStartSec = 8;
        TimeoutStopSec = 8;
        NoNewPrivileges = true;
      };
    };

    wayland.windowManager.hyprland.settings.bind = [
      (bind shortcut (command "desktop-dictation start") {})
      (bind shortcut (command "desktop-dictation stop") {release = true;})
    ];
  };
}
