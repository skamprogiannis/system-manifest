# Maintainer Notes

Detailed development and troubleshooting rules for `system-manifest`. Agents should start with [AGENTS.md](../AGENTS.md); consult this guide when touching relevant code.

## Agent Tips

- **Session Info:** `/session` command.
- **Git & Gens:** Keep git commits atomic and descriptive.
- **Commit Format:** Use **Conventional Commits** (`type(scope): message`).
  - Types: `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`, `revert`.
  - Scopes: `desktop`, `usb`, `laptop`, `common`, `home`, `system`, or specific module names.
  - Example: `feat(desktop): enable steam and gamemode`
  - Example: `fix(usb): correct luks mounting path`
- **Standard Git Repository:** `/home/stefan/system-manifest` is the repository and flake root, with standard `.git`.
  - Isolated workspaces for agents or subtasks are created in `/tmp/` using standard git worktrees: `git worktree add /tmp/<dir> -b <branch> main` (or `--detach`).
  - List active worktrees: `git worktree list`
  - Remove merged worktree: `git worktree remove /tmp/<dir>` and prune: `git worktree prune`.
  - Run editing/build/git commands directly from `/home/stefan/system-manifest`.
- **System Git:** Ensure `git` stays in `hosts/common/default.nix` under `environment.systemPackages` (required for Flakes).
- **Global Agent Instructions Source:** Machine-wide agent defaults are edited in `modules/home/codex/instructions.md` (for `~/.codex/AGENTS.md`) and `modules/home/antigravity/instructions.md` (for `~/.gemini/config/AGENTS.md`), which are synced via Home Manager when you run `nixos-rebuild switch`. The conditional delegation policy in `modules/home/codex/delegation.md` is installed as `~/.codex/DELEGATION.md`. Restart clients after activation to load the new global instructions.
- **Codex Upgrades:** Update the shared version in `modules/home/codex/version.txt` and the release hash in `modules/home/codex/default.nix`. Verify the built Codex package and managed daemon. `script-smoke` includes that package smoke check; equivalent focused validation is suitable when broader shell checks are unaffected.
- **Claude Code:** Use the package from pinned Nixpkgs. The Codex module exports the shared skill and MCP catalogs; Claude links the same skill derivations and merges its own user-scoped MCP definitions. Validate with `nix build .#checks.x86_64-linux.claude-code` and the host configuration contracts. Close Claude sessions before rebuilding to avoid concurrent state writes. See [the workflow](../modules/home/claude-code/README.md).
- **OpenCode:** Home Manager installs [global instructions](../modules/home/opencode/instructions.md) at `~/.config/opencode/AGENTS.md`. OpenCode discovers the shared catalog directly from `~/.agents/skills`. It receives the shared MCP servers (Context7, Etsy, Linear) declaratively plus a Google Workspace MCP server (`google-workspace`) running `taylorwilsdon/workspace-mcp@2.10.0` in read-only mode and a Microsoft 365 MCP server (`ms365_vera`) running `@softeria/ms-365-mcp-server@0.126.0` in read-only mode against the shared antigravity token state. To upgrade OpenCode, update the release version and published Linux baseline archive hash in [the package](../modules/home/opencode/package.nix); to upgrade the Google server, bump the `uvx` pin in `modules/home/opencode/default.nix`; to upgrade the Microsoft 365 server, bump the `npx` pin in both `modules/home/opencode/default.nix` and `modules/home/antigravity/default.nix`. Codex runs the same server from a hand-managed `[mcp_servers.ms365_vera]` entry in `~/.codex/config.toml` that the seed deliberately does not declare, so `merge-config.py` preserves it: bump that entry too, and do not move the server into `agentMcpServers`, or the seed would replace it and drop its `startup_timeout_sec = 60`. Validate CLI startup, shared skill discovery, and MCP list in an isolated home.
- **Codex Package Layout:** Preserve the upstream release package, including `codex-package.json`, `bin/codex`, `bin/codex-code-mode-host`, `codex-path/rg`, and `codex-resources/bwrap`. Keep the direnv wrapper outside that package and execute its absolute `bin/codex` path. Verify actual daemon start, managed-package copy, version, and stop in isolated test state; `--version` and `exec` alone do not test interactive daemon startup.
- **Squash Fix Chains:** If you need multiple attempts to fix something, squash them into a single commit before pushing (`git rebase -i` or `git commit --amend`). Avoid pushing fix→fix→fix chains that clutter history.

- **Git Hygiene:** Always commit before `nixos-rebuild switch` so `nixos-rebuild list-generations` records a clean configuration revision for rollback and history tracking.
- **README Updates:** Update `README.md` with significant durable changes. Keep it high-level: document capabilities, workflows, and entrypoints, not transient UI behavior or implementation trivia.
- **Autonomy:** You are authorized to run `sudo nixos-rebuild switch --flake` autonomously when requested or implied by the workflow (e.g., "rebuild").
- **Revision Tracking:** Keep `system.configurationRevision = inputs.self.rev or inputs.self.dirtyRev or null;` in `hosts/common/default.nix` so `nixos-rebuild list-generations` shows the commit hash.
- **Host Build:** Build or dry-build the affected host when integration or deployment warrants it; an actual build satisfies the dry-build purpose.
- **Build Memory:** On constrained machines, run Nix commands sequentially with `--max-jobs 1 --cores 1` and monitor available RAM as well as disk space. Core limits reduce concurrency; they do not impose a memory ceiling.
- **Ghostty Package:** Use the stable package from system Nixpkgs so the terminal and graphics libraries share a package set. Its NixOS binary cache avoids development builds that can exceed local RAM even with one compiler worker.
- **Semgrep Compatibility:** Semgrep 1.180.0 retains MCP 1 because its frontend imports FastMCP. On x86_64 Linux, its core build uses patchelf 0.15.2 while stock patchelf is 0.19.2; newer patchers abort on that wheel's ELF layout. The ELF override preserves upstream strip/RPATH safeguards and expires when either version changes. The script smoke check scans local positive and clean fixtures through the installed frontend.
- **Codex Sandbox Nix:** If a Nix command fails inside Codex with `fetcher-cache-v*.sqlite` / `eval-cache-v*.sqlite` access errors or `cannot connect to socket at '/nix/var/nix/daemon-socket/socket': Operation not permitted`, treat it as sandboxing and rerun the same command with escalation instead of changing Nix config.
- **AppImages:** When wrapping AppImages with `appimageTools`, ensure common libraries like `webkitgtk`, `gtk4`, `libadwaita`, `graphene`, and `libsoup_3` are included in `extraPkgs` if the app has a GUI. Also include `gnome-themes-extra` and `gtk3` if theme errors occur.
- **Pear Runtime**: Apps like PearPass may take several minutes to load on the first run due to P2P network discovery.
- **Program Organization**: Organize `home.packages` in `home.nix` using clear comments for categories:
  - `GUI`: Desktop applications (Discord, Obsidian, etc.)
  - `CLI / Tools`: Command-line utilities and development tools.
  - `Disk Utilities`: Partitioning and file system tools.
  - `Fonts`: Icons and system fonts.
  - Keep each list alphabetical within its category for readability.
- **System Packages**: Only put essential bootstrap tools (like `git` if required by flakes for non-home-manager operations) in `hosts/common/default.nix`. Prefer `home.packages` for most user software.
- **Package Ownership**: Keep system service dependencies, greeter assets, and host diagnostic/recovery tools in their owning NixOS modules. Give application packages their own libraries/codecs and service units their own tool PATH instead of installing private dependencies globally. Personal applications and interactive tools belong in Home Manager; dedicated application modules own their installation. Repeated store paths from modules with distinct roles do not by themselves indicate redundant ownership.
- **Code Organization**: Modularize configurations into `modules/` (e.g., `modules/git.nix`, `modules/hyprland.nix`) to keep `home.nix` clean.
- **Comments**: Keep comments focused on "why" or "what" (e.g., "# Wrapper for native messaging"). Do NOT add meta-comments about your actions (e.g., "# I added this because user asked").
- **No Commented-Out Code**: Do not leave commented-out code blocks. Use git history if you need to revert or reference old code.

- **Rebuild Delegation:** When delegation is explicitly authorized or the session uses `codex-auto`, a bounded subagent may handle long rebuild validation. Plain `codex` handles it in the main session unless the user asks for delegation.
- **Bug Reporting:** Prioritize a reproduction test before attempting a fix, then verify it passes. Delegate bounded implementation or validation work only when delegation is authorized.
- **Proportional Validation:** Select relevant package and contract checks based on affected behavior and risk. Build or dry-build the desktop before desktop deployment or when desktop integration changes. Reserve full `nix flake check` for broad shared changes, uncertain impact, or comprehensive validation. Review docs-only changes for source accuracy and links.
- **CI Shape:** `checks/registry.nix` owns exported checks and CI lane/ownership metadata. GitHub Actions evaluates all hosts, selects checks conservatively from changed paths, shares one store for lightweight support checks, and serializes affected host builds with their installed-environment integrations. Weekly/manual runs validate the complete registry. The hosted workflows are currently disabled on GitHub; validate locally (see [CI](ci.md)). Main selection includes changes since the last successful ancestor run; unknown paths or missing baselines select everything. Keep selector/result regression fixtures and check coverage in sync. Lightweight checks must consume exact packages/configuration artifacts rather than complete Home Manager environments; preserve assembled activation and final installation assertions in host integration checks.
- **ShellCheck Scope:** ShellCheck lints generated Home Manager shell entrypoints, host variants, extracted USB updater fragments, and standalone script fixtures registered in `checks/context.nix`. Register new shell sources there.
- **Deadnix Hygiene:** Run `deadnix` after significant Nix refactors, package sweeps, or module rewiring before committing. Treat it as an occasional cleanup check, not a required gate for tiny config edits.
- **Validation vs Deployment:** CI and `nix flake check` only validate buildability and scripted checks. Activate only when requested or already authorized: `nixos-rebuild switch --flake .#desktop` for desktop, `nixos-rebuild switch --flake .#laptop` for laptop, and `update-usb` for the USB image.

## Greenfield Projects: Spec Kit Workflow

Use **Spec Kit** (`specify` CLI) for substantial greenfield projects intended for ongoing development. Small experiments and throwaway prototypes may start directly; honor an explicitly requested workflow. The Codex integration installs skills in `.agents/skills` and invokes them as `$speckit-*`.

- **Initialize a project:** `specify init <PROJECT_NAME> --integration codex` (run in the project directory)
- **Skills available after init:**
  - `$speckit-constitution` — Define guiding principles
  - `$speckit-specify` — Describe what to build
  - `$speckit-plan` — Generate an implementation plan
  - `$speckit-tasks` — Break down work into tasks
  - `$speckit-implement` — Trigger implementation workflow
- The `specify` binary is installed declaratively via a `uvx` wrapper — no manual installation needed.

## Known Issues / Fixes

- **Attribute Re-definition:** Nix doesn't allow defining the same attribute set key (like `home.file`) multiple times in the same file. You must merge them into a single block.

- **USB Tool Environments:** `setup-persistent-usb` and `update-usb` bootstrap their required Nix tool environments; use those commands directly. For manual disk operations, provide the required utilities, for example `sudo nix-shell -p gptfdisk parted cryptsetup dosfstools e2fsprogs util-linux --run '<command>'`.
- **Neovim Swap Files:** Investigate the named swap file and any active editor first; preserve recoverable edits before removing a confirmed stale swap.

For subsystem-specific requirements, also read [desktop maintenance](system.md#desktop-maintenance), [USB maintainer constraints](usb.md#maintainer-constraints), and [CI maintainer rules](ci.md#maintainer-rules).
