# Shared agent skills

Home Manager installs one catalog of skill packages on the desktop, laptop and
USB hosts. Codex and OpenCode discover it under `~/.agents/skills`; Claude Code
links the same packages under `~/.claude/skills`, and Antigravity uses
`~/.gemini/config/skills`. `codex-auto` uses the same Codex installation.

The catalog retains Modern Web Guidance and the existing review, design,
debugging and browser skills. Four focused upstream skills extend it:

| Skill | Purpose |
| --- | --- |
| `svelte-core-bestpractices` | Official Svelte guidance on runes, reactivity, effects, props, context, events and component patterns, with bundled references. |
| `svelte-code-writer` | Official Svelte documentation lookup and diagnostic commands for components and Svelte modules. |
| `cloudflare` | Official product guidance and bundled references for R2, caching, networking, security and other Cloudflare services. |
| `web-perf` | Browser performance audits, Core Web Vitals, resource loading and source analysis. |

Svelte Code Writer is a skill that invokes the CLI shipped in `@sveltejs/mcp`.
It does not require a continuously registered Svelte MCP server. The package
version in its commands follows the pinned upstream source; Node and npm are
already installed on every host. First use downloads the npm package and its
dependencies, while documentation lookup also needs network access. The skill's
shell examples are adapted to preserve Svelte rune names literally.

Web Performance uses available browser/performance tools. Chrome DevTools MCP is
optional and is not registered by this skill installation; when it is absent,
source/network analysis remains available and the agent must distinguish that
from measured browser metrics. Cloudflare's optional sibling skills are not
installed; their links point to the pinned upstream revision.

The official sources are [Svelte AI tools](https://github.com/sveltejs/ai-tools)
and [Cloudflare Skills](https://github.com/cloudflare/skills), locked in
`flake.lock`. Update the two inputs deliberately, then run the `codex-skills`
and `host-configuration-contracts` checks. Activate the Home Manager generation
through the normal host rebuild to make catalog changes available locally.
