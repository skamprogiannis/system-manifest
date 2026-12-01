{ctx}: let
  inherit (ctx) pkgs;
  home = ctx.homeConfig "desktop";
  claude = ctx.homePackage "desktop" "claude-code";
in {
  claude-code = pkgs.runCommand "claude-code-check" {
    nativeBuildInputs = [pkgs.python3];
  } ''
    set -euo pipefail
    export HOME="$PWD/home"
    mkdir -p "$HOME/.codex"
    run() { "$@"; }

    # Exercise the actual activation scripts in an isolated home.
    ${home.home.activation.ensureWritableCodexConfig.data}
    ${home.home.activation.ensureClaudeMcpConfig.data}
    python3 ${./claude-mcp-test.py} "$HOME" ${../modules/home/claude-code/merge-mcp.py}
    ${home.home.activation.ensureClaudeSettings.data}
    python3 ${./claude-settings-test.py} "$HOME" ${../modules/home/claude-code/merge-settings.py} \
      ${home.home.file.".claude/themes/catppuccin-${home.catppuccin.flavor}.json".source}
    ${claude}/bin/claude --version
    touch "$out"
  '';
}
