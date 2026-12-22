{
  config,
  lib,
  pkgs,
  agentSkills,
  agentMcpServers,
  ...
}: let
  flavor = config.catppuccin.flavor;
  themeSlug = "catppuccin-${flavor}";
  # Built from the shared Catppuccin palette so the theme tracks the flavor
  # that the rest of the desktop uses.
  catppuccinTheme = pkgs.runCommand "claude-${themeSlug}.json" {} ''
    ${pkgs.python3}/bin/python3 ${./catppuccin-theme.py} \
      ${config.catppuccin.sources.palette}/palette.json ${flavor} "$out"
  '';
  statusline = pkgs.writeShellApplication {
    name = "claude-statusline";
    runtimeInputs = [pkgs.coreutils pkgs.jq];
    text = builtins.readFile ./statusline.sh;
  };
  # Settings owned by this configuration. Claude Code keeps writing its own
  # state to the same file, so the merge below only overrides these keys.
  settingsSeed = pkgs.writeText "claude-settings-seed.json" (builtins.toJSON {
    theme = "custom:${themeSlug}";
    editorMode = "vim";
    preferredNotifChannel = "terminal_bell";
    permissions.defaultMode = "auto";
    useAutoModeDuringPlan = true;
    worktree.baseRef = "head";
    statusLine = {
      type = "command";
      command = "${statusline}/bin/claude-statusline";
    };
  });
  mcpSeed = pkgs.writeText "claude-mcp-seed.json" (builtins.toJSON {
    mcpServers = lib.mapAttrs (_: server:
      if server ? url
      then server // {type = "http";}
      else {type = "stdio"; args = [];} // server)
    (removeAttrs agentMcpServers ["openaiDeveloperDocs"]);
  });
  # Nixpkgs builds Claude Code from the upstream release manifest. Pinning the
  # manifest here keeps the Nixpkgs recipe and wrapper while letting the CLI
  # version move independently of the Nixpkgs input.
  claudeCode = pkgs.claude-code.override {
    manifest = lib.importJSON ./manifest.zst.json;
  };
  skillHomeFiles = builtins.listToAttrs (map (skill: {
    name = ".claude/skills/${skill.name}";
    value.source = skill.package;
  }) agentSkills);
in {
  home.packages = [claudeCode];

  home.file = skillHomeFiles // {
    ".claude/CLAUDE.md".source = ./instructions.md;
    ".claude/themes/${themeSlug}.json".source = catppuccinTheme;
  };

  home.activation.ensureClaudeSettings = lib.hm.dag.entryAfter ["linkGeneration"] ''
    run mkdir -p "$HOME/.claude"
    run ${pkgs.python3}/bin/python3 ${./merge-settings.py} ${settingsSeed} "$HOME/.claude/settings.json"
  '';

  # Claude owns its writable account, project trust and user MCP configuration.
  # Merge only the shared server definitions; never import Codex credentials.
  home.activation.ensureClaudeMcpConfig = lib.hm.dag.entryAfter ["linkGeneration"] ''
    run ${pkgs.python3}/bin/python3 ${./merge-mcp.py} ${mcpSeed} "$HOME/.claude.json"
  '';
}
