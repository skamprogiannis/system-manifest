{
  lib,
  pkgs,
  agentSkills,
  agentMcpServers,
  ...
}: let
  mcpSeed = pkgs.writeText "claude-mcp-seed.json" (builtins.toJSON {
    mcpServers = lib.mapAttrs (_: server:
      if server ? url
      then server // {type = "http";}
      else {type = "stdio"; args = [];} // server)
    (removeAttrs agentMcpServers ["openaiDeveloperDocs"]);
  });
  skillHomeFiles = builtins.listToAttrs (map (skill: {
    name = ".claude/skills/${skill.name}";
    value.source = skill.package;
  }) agentSkills);
in {
  home.packages = [pkgs.claude-code];

  home.file = skillHomeFiles // {
    ".claude/CLAUDE.md".source = ./instructions.md;
  };

  # Claude owns its writable account, project trust and user MCP configuration.
  # Merge only the shared server definitions; never import Codex credentials.
  home.activation.ensureClaudeMcpConfig = lib.hm.dag.entryAfter ["linkGeneration"] ''
    run ${pkgs.python3}/bin/python3 ${./merge-mcp.py} ${mcpSeed} "$HOME/.claude.json"
  '';
}
