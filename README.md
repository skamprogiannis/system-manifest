# NixOS System Manifest

Personal, flake-based NixOS configuration with Home Manager, Hyprland, Dank Material Shell (DMS), and a portable USB installation.

One flake builds three machines from shared modules. `nix flake check` builds every host and runs the regression checks registered in `checks/registry.nix`, including ShellCheck on generated scripts. Each deployment is a committed revision that NixOS can roll back to.

NixOS owns bootstrap tools, system services, hardware integration, and greeter assets. Home Manager owns personal applications and tools; application packages and service environments supply their private runtime dependencies, including media codecs.

## Hosts

| Host | Purpose |
| --- | --- |
| `desktop` | NVIDIA desktop: full Hyprland environment, gaming, local AI, development tools |
| `laptop` | UEFI dual-boot Hyprland workstation |
| `usb` | Portable NixOS with persistent encrypted storage and optional RAM/host-scratch boot modes |

## Highlights

- **Desktop:** Hyprland, DMS, stable Ghostty from Nixpkgs, optional tmux for detachable terminal sessions, wallpaper-driven theming, Vesktop, Brave, Firefox, Spotify, Proton VPN, and the PearPass password manager. The NVIDIA desktop uses normal compositor scheduling to avoid real-time CPU-limit termination during display changes; see [desktop maintenance](docs/system.md#nvidia-compositor-scheduling).
- **Development:** Go 1.27.5, Python, TypeScript, Neovim/Nixvim, Codex CLI, Claude Code, the Voiden API client, reusable skills, and static-analysis tools on all hosts. Codex, Claude, OpenCode and Antigravity share the [skill catalog](docs/agent-skills.md), including official Svelte and Cloudflare guidance, web performance, Modern Web Guidance, and selected marketing, SEO, AI-search, conversion and copywriting skills. Codex defaults to GPT-6.2 Sol. Opt-in `codex-auto` enables bounded native delegation with task-specific model/effort choices and native auto-review.
- **Local AI:** Desktop-only Ollama models, on-demand Open WebUI (DMS launcher), and always-on local SearXNG.
- **Gaming:** Steam with GameMode and Gamescope on the desktop; portable Steam on the USB, with a temporary host-SSD library in host-scratch boots.
- **Productivity:** Dux Files (`Super+E`, folder links, and portal open/save dialogs), terminal Yazi (`y`), Transmission, desktop-only local Whisper dictation (hold `Super+T`; the text is copied to the clipboard), Obsidian, LibreOffice on the desktop, and screenshots (`Print`).
- **Portability:** USB squashfs store, rollback generations, shared DMS appearance with portable display handling, optional encrypted host scratch, and Codex session sync.

## Getting started

Run these commands **from the system-manifest repository**, not another project's flake:

```bash
cd ~/system-manifest
git pull --ff-only
nixos-rebuild dry-build --flake .#desktop
sudo nixos-rebuild switch --flake .#desktop
```

For the laptop, use `.#laptop`. Update the USB using:

```bash
sudo update-usb ~/system-manifest
```

Deployment is manual. `nix flake check` validates configured host and support checks; it does not activate a host or replace device testing.

## Everyday commands

| Command | Purpose |
| --- | --- |
| `ai-search launch` | Start Open WebUI and open its standalone Brave window |
| `ai-search start\|stop\|status` | Control Open WebUI independently |
| `searxngctl start\|stop\|status` | Control SearXNG (normally starts at boot) |
| `torrent gui` | Open Transmission's local interface |
| `tmux new -As work` | Create or reattach to an optional terminal session (`Ctrl+B`, then `D` detaches) |
| `codex-auto` | Start a local Codex session with bounded delegation and the workspace sidebar disabled |
| `codex-auto status` | Inspect native workflow ownership and local delegation limits (offline) |
| `agy` | Launch the official Antigravity CLI; authenticate interactively with a Google account |
| `opencode` | Launch the OpenCode CLI with the shared agent skills and MCP servers (Context7, Etsy, Linear) |
| `claude` | Launch Claude Code with the shared agent skills and MCP servers |
| `wallpaper-sync status --json` | Inspect desktop wallpaper synchronization |
| `nixos-usb-store-status` | Inspect USB store mode and host-partition fallback diagnostics |
| `usb-host-scratch status` | Inspect portable host-scratch state |
| `steam-host-scratch status\|checkpoint` | Inspect the USB host-scratch Steam client, or save its account and config state after exiting Steam |
| `codex-state-sync to-usb\|from-usb` | Sync active Codex sessions with the USB |
| `modern-web-guidance` | Local web-platform guidance and on-demand legacy scans with telemetry disabled |

To use ChatGPT-linked API credits with OpenCode, verify the grant in the linked OpenAI API organization's billing settings. In OpenCode, run `/connect`, choose **OpenAI → API key**, and enter a project key from that organization. Run `/models` and choose an OpenAI API model available to the project. [OpenAI API credit guide](https://developers.openai.com/api/docs/guides/chatgpt-api-credits)

On the desktop, `services.ollama.syncModels = true` removes **every undeclared Ollama model**, including manually downloaded models. The declared inventory lives in `hosts/desktop/default.nix`.

## Documentation

- [System and desktop reference](docs/system.md): local AI, inputs, visual environment, and installed commands.
- [USB operations](docs/usb.md): install, update, rollback, scratch modes, and session synchronization.
- [CI and validation](docs/ci.md): check registry, workflows, and validation expectations.
- [Maintainer notes](docs/maintainers.md) and [agent instructions](AGENTS.md): development conventions and subsystem invariants.
- [Visual design](DESIGN.md) and [product principles](PRODUCT.md).
- [Claude Code workflow](modules/home/claude-code/README.md): shared skills, user MCP configuration, and native delegation.
- [Codex workflow](modules/home/codex/WORKFLOW.md): global defaults are installed as `~/.codex/AGENTS.md`; the detailed delegation policy is loaded from `~/.codex/DELEGATION.md` when assigning agents.
- [Desktop dictation](modules/home/desktop-dictation/README.md): CPU-only Whisper service, privacy limits, and key bindings.

## License

Licensed under [GPL-3.0](LICENSE).
