# Claude Code workflow

Claude Code is installed on the desktop, laptop and USB hosts. Start with
`claude` and authenticate using your Claude account.

The package uses the Nixpkgs recipe with the release manifest pinned in
`manifest.zst.json`, so the CLI version does not wait for a Nixpkgs update. The
built-in updater is disabled. To upgrade, replace the manifest with the one
upstream publishes for the release, then rebuild:

```bash
base=https://downloads.claude.ai/claude-code-releases
curl -fsSL "$base/$(curl -fsSL "$base/latest")/manifest.zst.json" \
  -o modules/home/claude-code/manifest.zst.json
nix build .#checks.x86_64-linux.claude-code
```

- Global instructions: `~/.claude/CLAUDE.md`.
- Skills: `~/.claude/skills` links the same declarative skill packages used by
  Codex. Invoke a skill with `/skill-name` or let Claude discover it.
- MCP: Context7, Etsy and Linear use the shared Codex catalog, with explicit
  Claude stdio/HTTP transports. OpenAI Developer Docs is enabled only in Codex
  by default; add it manually to a project if working with OpenAI APIs. Run `/mcp` to connect or
  authenticate each service. Context7 uses the same local API-key helper.
  Other local Codex-only servers and credentials are not copied.

Home Manager merges the managed server definitions into writable
`~/.claude.json` on activation. Account/project state, unrelated servers and
local HTTP options for an unchanged endpoint are preserved. Invalid JSON or a
symlink is left untouched; resolve it before retrying activation. Close active
Claude sessions before rebuilding. No Claude OAuth tokens enter the Nix store.

## Settings and theme

Home Manager applies a small set of managed keys to `~/.claude/settings.json`
on activation: custom theme, vim editor mode, terminal-bell notifications, auto
permission mode (also during plan mode) and `worktree.baseRef = "head"`.
Everything else in that file, including `model`, plugins and other `/config`
toggles, is left as Claude Code wrote it. Changes made with `/config` to a
managed key last until the next rebuild, which restores the declared value.
Edit the seed in `default.nix` to change a managed key permanently.

`~/.claude/themes/catppuccin-<flavor>.json` is generated from the shared
Catppuccin palette and follows `catppuccin.flavor`. The theme uses the `dark`
base with truecolor overrides, so it needs a truecolor terminal. Reselect it
in `/theme` if a session starts with another theme.

The status line (`statusline.sh`, installed as `claude-statusline`) shows the
model and effort, working directory, session name, 5-hour (with time until it
resets) and 7-day subscription usage, context use and prompt-cache state. The
cache marker turns yellow when cold. Usage turns yellow at 75% and red at 90%.
Rate limits appear only for subscription accounts and only after the first
response in a session.

Bell notifications use Claude's `terminal_bell` channel. Ghostty turns the BEL
into Hyprland attention, and tmux forwards it with `bell-action any`.

## Delegation

Prefer native subagents for bounded exploration, implementation and independent
reviews. Use isolated worktrees for concurrent writers, and validate their
combined result in the main session. The global instructions bound delegation
as a policy; they do not enforce a hard spawn counter like `codex-auto`.

Use `/agents` for custom roles, `/model` for the main model, and native model
and effort choices for agent assignments. The global instructions describe the cost and risk
tradeoff between Sonnet at lower effort and Opus at high and leave the choice to
the session; agents never use xhigh or max unless asked. Agent teams are experimental, use more
of the subscription allowance and remain disabled by default. To opt in for a
specific session:

```bash
CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1 claude
```

See [subagents](https://code.claude.com/docs/en/sub-agents),
[agent teams](https://code.claude.com/docs/en/agent-teams) and
[MCP configuration](https://code.claude.com/docs/en/mcp).

The ChatGPT desktop GUI is no longer installed. Codex CLI, its native
delegation workflow and existing local user data are unchanged.
