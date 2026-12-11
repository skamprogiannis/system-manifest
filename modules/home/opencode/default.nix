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

  # Microsoft 365 (Vera) through the pinned Softeteria server, read-only with a
  # narrowed tool list. It reuses the antigravity token and account state, so
  # one sign-in serves both clients. Like context7, npx revalidates the npm
  # registry on every start, so prefer the warm cache.
  ms365VeraServer = {
    type = "local";
    command = [
      "${pkgs.nodejs}/bin/npx"
      "-y"
      "@softeria/ms-365-mcp-server@0.126.0"
      "--read-only"
      "--allowed-scopes"
      "User.Read Mail.Read"
      "--expected-username"
      "Vera_Bogiari@hotmail.gr"
      "--enabled-tools"
      "^(get-current-user|list-mail-folders|list-mail-messages|get-mail-message|get-mail-message-mime)$"
    ];
    environment = {
      MS365_MCP_TENANT_ID = "consumers";
      MS365_MCP_EXPECTED_USERNAME = "Vera_Bogiari@hotmail.gr";
      MS365_MCP_TOKEN_CACHE_PATH = "/home/stefan/.config/ms365-mcp-vera/token-cache.json";
      MS365_MCP_SELECTED_ACCOUNT_PATH = "/home/stefan/.config/ms365-mcp-vera/selected-account.json";
      MS365_MCP_REDACT_PII = "true";
      npm_config_prefer_offline = "true";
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
      "ms365_vera" = ms365VeraServer;
    };
in {
  programs.opencode = {
    enable = true;
    package = pkgs.callPackage ./package.nix {};
    context = ./instructions.md;
    settings.mcp.servers = mcpServers;
  };
}
