{ctx}: let
  inherit (ctx) pkgs self;
  runtime = pkgs.callPackage ../modules/home/desktop-dictation/package.nix {};
  home = self.nixosConfigurations.desktop.config.home-manager.users.stefan;
  enabled = home.system_manifest.desktopDictation.enable;
  bindings = builtins.toJSON home.wayland.windowManager.hyprland.settings.bind;
  hasPackage = name: builtins.any (package: pkgs.lib.getName package == name) home.home.packages;
  configured =
    if enabled
    then hasPackage "desktop-dictation" && pkgs.lib.hasInfix "desktop-dictation start" bindings && pkgs.lib.hasInfix "desktop-dictation stop" bindings
    else !(hasPackage "desktop-dictation") && !(pkgs.lib.hasInfix "desktop-dictation" bindings);
  serviceJson = pkgs.writeText "desktop-dictation-service.json" (builtins.toJSON home.systemd.user.services.desktop-dictation);
  environmentJson = pkgs.writeText "desktop-dictation-environment.json" (builtins.toJSON runtime.engineEnvironment);
in {
  desktop-dictation =
    assert pkgs.lib.assertMsg ((home.systemd.user.services ? desktop-dictation) == enabled && configured)
    "Desktop dictation service, command and Super+T bindings must match its setting.";
      pkgs.runCommand "desktop-dictation-check" {
        nativeBuildInputs = [runtime.python];
      } ''
        ${pkgs.lib.optionalString enabled ''
          test -x ${ctx.homePackage "desktop" "desktop-dictation"}/bin/desktop-dictation
          python3 - ${serviceJson} ${environmentJson} ${runtime} <<'PY'
          import json
          from pathlib import Path
          import sys

          unit = json.loads(Path(sys.argv[1]).read_text())
          environment = json.loads(Path(sys.argv[2]).read_text())
          runtime = Path(sys.argv[3])
          assert not unit.get("Install", {}).get("WantedBy"), "dictation must stay on demand"
          service = unit["Service"]
          command = service["ExecStart"]
          command = command[0] if isinstance(command, list) else command
          assert command == f"{runtime}/bin/desktop-dictation-service --port 11437 --runtime-dir %t/desktop-dictation"
          assert service["MemoryHigh"] == "700M" and service["MemoryMax"] == "1G"
          assert service["RuntimeDirectoryMode"] == "0700" and service["UMask"] == "0077"
          assert environment["CUDA_VISIBLE_DEVICES"] == ""
          assert all(Path(environment[key]).exists() for key in ("WHISPER_BIN", "WHISPER_MODEL", "PW_RECORD_BIN"))
          assert {path.name for path in (runtime / "lib").iterdir()} == {"service.py", "engine.py"}
          assert {path.name for path in (runtime / "bin").iterdir()} == {"desktop-dictation-service"}
          print("CPU-only desktop dictation packaging passed.")
          PY
        ''}
        touch "$out"
      '';
}
