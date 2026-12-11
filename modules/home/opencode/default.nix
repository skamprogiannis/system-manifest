{
  lib,
  pkgs,
  agentMcpServers,
  ...
}: let
  # OpenCode speaks its own V2 shape and authenticates remote servers over
  # OAuth, so Linear needs no stored credential. openaiDeveloperDocs stays out
  # of this client, matching Claude Code.
  sharedServers = lib.mapAttrs (_: server:
    if server ? url
    then {type = "remote"; inherit (server) url;}
    else {
      type = "local";
      command = [server.command] ++ (server.args or []);
    })
  (removeAttrs agentMcpServers ["openaiDeveloperDocs"]);

  # Google Workspace MCP (taylorwilsdon/google_workspace_mcp via uvx).
  # Requires user to:
  #   1. Create a Google Cloud project, enable the needed Workspace APIs, and
  #      configure an OAuth Desktop client (client_secret.json).
  #   2. Place client_secret.json at ~/.config/workspace-mcp/client_secret.json
  #      (chmod 600).
  #   3. On first OpenCode run, sign in via the browser OAuth flow.
  # Runs read-only with core tool tier across Gmail, Drive, Calendar, Docs,
  # Sheets, Slides, Tasks, Contacts.
  googleWorkspaceServer = {
    type = "local";
    command = [
      "${pkgs.uv}/bin/uvx"
      "workspace-mcp@2.10.0"
      "--transport"
      "stdio"
      "--tool-tier"
      "core"
      "--tools"
      "gmail"
      "drive"
      "calendar"
      "docs"
      "sheets"
      "slides"
      "tasks"
      "contacts"
      "--read-only"
    ];
    environment = {
      MCP_ENABLE_OAUTH21 = "true";
      GOOGLE_CLIENT_SECRET_PATH = "~/.config/workspace-mcp/client_secret.json";
    };
  };

  mcpServers =
    sharedServers
    // {
      # The shared context7 wrapper shells out to npx, which revalidates the npm
      # registry on every start. Prefer the warm cache so a stalled network
      # cannot push startup past the MCP startup timeout.
      context7 = sharedServers.context7 // {environment.npm_config_prefer_offline = "true";};
      "google-workspace" = googleWorkspaceServer;
    };
in {
  programs.opencode = {
    enable = true;
    package = pkgs.callPackage ./package.nix {};
    context = ./instructions.md;
    settings.mcp.servers = mcpServers;
  };
}
