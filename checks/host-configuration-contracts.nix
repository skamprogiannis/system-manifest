{ctx}: let
  inherit (ctx.pkgs) lib;
  desktop = ctx.self.nixosConfigurations.desktop.config;
  home = desktop.home-manager.users.stefan;
  usb = ctx.self.nixosConfigurations.usb.config;
  usbLidPolicy = usb.services.logind.settings.Login;
  portableBatteryTelemetry =
    usb.services.upower.enable
    && ctx.self.nixosConfigurations.laptop.config.services.upower.enable;
  usbLidIgnored =
    usbLidPolicy.HandleLidSwitch
    == "ignore"
    && usbLidPolicy.HandleLidSwitchExternalPower == "ignore"
    && usbLidPolicy.HandleLidSwitchDocked == "ignore";
  aiServicesConfigured =
    desktop.services.open-webui.enable
    && desktop.services.searx.enable
    && desktop.systemd.services.open-webui.wantedBy == []
    && builtins.elem "multi-user.target" desktop.systemd.services.searx.wantedBy
    && desktop.services.open-webui.host == "127.0.0.1"
    && desktop.services.searx.settings.server.bind_address == "127.0.0.1"
    && !desktop.services.open-webui.openFirewall
    && !desktop.services.searx.openFirewall
    && !(builtins.elem "searx.service" desktop.systemd.services.open-webui.wants);
  hasCommand = name:
    builtins.any
    (package: lib.getName package == name)
    home.home.packages;
  hasLauncher =
    home.xdg.desktopEntries ? open-webui
    && home.xdg.desktopEntries.open-webui.exec == "ai-search launch"
    && !home.xdg.desktopEntries.open-webui.terminal;
  guiRemovedOnAllHosts = builtins.all (host:
    !(builtins.any (package: lib.getName package == "chatgpt-desktop")
      (ctx.homeConfig host).home.packages))
  ctx.registry.host;
  bannerlordAdaptersRemoved = builtins.all (host: let
    hostHome = ctx.homeConfig host;
  in
    !(hostHome.systemd.user.services ? bannerlord-codex)
    && !(hostHome.systemd.user.services ? player2-ai-influence)
    && !(hostHome.systemd.user.services ? bannerlord-speech)
    && !(builtins.any (package: builtins.elem (lib.getName package) ["bannerlord-codex" "player2-bannerlord" "bannerlord-speech-runtime"]) hostHome.home.packages))
  ctx.registry.host;
  claudeOnAllHosts = builtins.all (host: let
    hostHome = ctx.homeConfig host;
  in
    builtins.any (package: lib.getName package == "claude-code") hostHome.home.packages
    && toString hostHome.home.file.".claude/CLAUDE.md".source == toString ../modules/home/claude-code/instructions.md)
  ctx.registry.host;
  sharedAgentSkillsOnAllHosts = builtins.all (host: let
    files = (ctx.homeConfig host).home.file;
    sharedSkills = builtins.filter (name: lib.hasPrefix ".agents/skills/" name) (builtins.attrNames files);
    hasSameSkills = prefix: let
      clientSkills = builtins.filter (name: lib.hasPrefix prefix name) (builtins.attrNames files);
    in
      builtins.length sharedSkills
      == builtins.length clientSkills
      && builtins.all (name: let
        clientName = prefix + lib.removePrefix ".agents/skills/" name;
      in
        builtins.hasAttr clientName files
        && toString files.${name}.source == toString files.${clientName}.source)
      sharedSkills;
  in
    sharedSkills
    != []
    && builtins.all hasSameSkills [".claude/skills/" ".gemini/config/skills/"])
  ctx.registry.host;
  openCodeOnAllHosts = builtins.all (host: let
    hostHome = ctx.homeConfig host;
    openCode = hostHome.programs.opencode;
    servers = openCode.settings.mcp.servers;
    sharedNames = ["context7" "etsy" "linear" "google-workspace" "ms365_vera"];
    gw = servers."google-workspace" or {};
    googleWorkspaceCommand = gw.command or [];
    googleWorkspaceEnv = gw.environment or {};
    ms365 = servers.ms365_vera or {};
    ms365Command = ms365.command or [];
    ms365Env = ms365.environment or {};
  in
    openCode.enable
    && builtins.elem openCode.package hostHome.home.packages
    && toString hostHome.xdg.configFile."opencode/AGENTS.md".source == toString ../modules/home/opencode/instructions.md
    && (builtins.sort builtins.lessThan (builtins.attrNames servers)) == (builtins.sort builtins.lessThan sharedNames)
    && servers.context7.type == "local"
    && ms365.type == "local"
    && builtins.elem "--read-only" ms365Command
    && builtins.elem "@softeria/ms-365-mcp-server@0.126.0" ms365Command
    && ms365Env.MS365_MCP_REDACT_PII == "true"
    && servers.etsy == {type = "remote"; url = "https://mcp.api.etsycloud.com/mcp";}
    && servers.linear == {type = "remote"; url = "https://mcp.linear.app/mcp";}
    && gw.type == "local"
    && builtins.any (lib.hasSuffix "/uvx") googleWorkspaceCommand
    && builtins.elem "--tool-tier" googleWorkspaceCommand
    && builtins.elem "core" googleWorkspaceCommand
    && builtins.elem "--tools" googleWorkspaceCommand
    && builtins.elem "gmail" googleWorkspaceCommand
    && builtins.elem "drive" googleWorkspaceCommand
    && builtins.elem "calendar" googleWorkspaceCommand
    && builtins.elem "docs" googleWorkspaceCommand
    && builtins.elem "sheets" googleWorkspaceCommand
    && builtins.elem "slides" googleWorkspaceCommand
    && builtins.elem "tasks" googleWorkspaceCommand
    && builtins.elem "contacts" googleWorkspaceCommand
    && builtins.elem "--read-only" googleWorkspaceCommand
    && googleWorkspaceEnv.MCP_ENABLE_OAUTH21 == "true"
    && googleWorkspaceEnv.GOOGLE_CLIENT_SECRET_PATH == "~/.config/workspace-mcp/client_secret.json")
  ctx.registry.host;
  wallpaperToolsOnAllHosts = builtins.all (host: let
    system = ctx.self.nixosConfigurations.${host}.config;
    pkgs = ctx.self.nixosConfigurations.${host}.pkgs;
    daemonPath = map toString system.systemd.user.services.skwd-walld.path;
  in
    builtins.all (package: builtins.elem (toString package) daemonPath)
    [pkgs.bash pkgs.matugen pkgs.steamcmd pkgs.util-linux])
  ctx.registry.host;
  lockRestoreOnAllHosts =
    builtins.all
    (host: (ctx.homeConfig host).wayland.windowManager.hyprland.settings.config.misc.allow_session_lock_restore or false)
    ctx.registry.host;
  usbDmsWatchdogRemoved = !((ctx.homeConfig "usb").systemd.user.services ? dms-hyprland-event-watchdog);
  filesOnAllHosts = builtins.all (host: let
    system = ctx.self.nixosConfigurations.${host}.config;
    home = ctx.homeConfig host;
    files = home.programs.dux-files;
    portals = system.xdg.portal.config.hyprland;
  in
    files.enable
    && !files.systemd.enable
    && !files.portal.enable
    && builtins.elem files.package home.home.packages
    && builtins.elem files.quickshell.package home.home.packages
    && builtins.elem files.package home.dbus.packages
    && builtins.elem files.package system.xdg.portal.extraPortals
    && home.xdg.mimeApps.defaultApplications."inode/directory" == ["dev.duxlabs.files.desktop"]
    && portals."org.freedesktop.impl.portal.FileChooser" == "dfiles;gtk"
    && portals."org.freedesktop.impl.portal.Settings" == "gtk"
    && portals."org.freedesktop.impl.portal.ScreenCast" == "hyprland"
    && portals."org.freedesktop.impl.portal.Screenshot" == "hyprland"
    && home.programs.yazi.enable
    && home.programs.yazi.shellWrapperName == "y")
  ctx.registry.host;
in {
  host-configuration-contracts = assert lib.assertMsg ctx.spotifyPlayerRemoved
  "spotify_player and its service/auth migration must remain removed from every host.";
  assert lib.assertMsg (aiServicesConfigured && hasCommand "ai-search" && hasCommand "searxngctl" && hasLauncher)
  "Desktop AI search must use an on-demand Open WebUI launcher, an always-on local SearXNG, and independent commands.";
  assert lib.assertMsg filesOnAllHosts
  "Dux Files must handle folders and file chooser portals on every host, with on-demand activation, GTK fallback, and terminal Yazi preserved.";
  assert lib.assertMsg portableBatteryTelemetry
  "USB and laptop hosts must provide DMS battery telemetry.";
  assert lib.assertMsg usbLidIgnored
  "USB must ignore lid closure on battery, AC, and while docked.";
  assert lib.assertMsg guiRemovedOnAllHosts
  "The ChatGPT desktop application must not be installed.";
  assert lib.assertMsg bannerlordAdaptersRemoved
  "The retired Bannerlord Codex, Player2 and speech tooling must not be installed.";
  assert lib.assertMsg claudeOnAllHosts
  "Claude Code and its global instructions must be installed on every host.";
  assert lib.assertMsg sharedAgentSkillsOnAllHosts
  "Codex/OpenCode, Claude Code and Antigravity must receive identical skill packages on every host.";
  assert lib.assertMsg openCodeOnAllHosts
  "OpenCode and its global instructions must be installed on every host.";
  assert lib.assertMsg wallpaperToolsOnAllHosts
  "The wallpaper daemon must retain its shell, Matugen, SteamCMD, and setsid tools on every host.";
  assert lib.assertMsg lockRestoreOnAllHosts
  "Every host must let a replacement locker restore a crashed session lock.";
  assert lib.assertMsg usbDmsWatchdogRemoved
  "USB must not restart the DMS locker in response to a Hyprland event-socket log message.";
    ctx.pkgs.runCommand "host-configuration-contracts-check" {} ''
      touch "$out"
    '';
}
