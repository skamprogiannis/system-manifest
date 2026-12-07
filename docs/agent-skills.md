# Shared agent skills

Home Manager installs one catalog of skill packages on the desktop, laptop and
USB hosts. Codex and OpenCode discover it under `~/.agents/skills`; Claude Code
links the same packages under `~/.claude/skills`, and Antigravity uses
`~/.gemini/config/skills`. `codex-auto` uses the same Codex installation.

The catalog retains Modern Web Guidance and the existing review, design,
debugging and browser skills, with focused upstream guidance for web development
and marketing:

| Skill | Purpose |
| --- | --- |
| `svelte-core-bestpractices` | Official Svelte guidance on runes, reactivity, effects, props, context, events and component patterns, with bundled references. |
| `svelte-code-writer` | Official Svelte documentation lookup and diagnostic commands for components and Svelte modules. |
| `cloudflare` | Official product guidance and bundled references for R2, caching, networking, security and other Cloudflare services. |
| `web-perf` | Browser performance audits, Core Web Vitals, resource loading and source analysis. |
| `extract-taste` | Measures a website, image, video or app and writes a `taste/<slug>/` canvas of its palette, fonts, type scale and key elements to build from. |
| `product-marketing` | Shared project marketing context, positioning, audience, brand voice and verified learnings. |
| `ai-seo` | AI answer-engine visibility checks, citation patterns, extractable content and AI crawler access. |
| `seo-audit` | Evidence-led technical SEO, crawl and index checks, and prioritized recommendations. |
| `schema` | Structured data and search rich-result eligibility and validation. |
| `cro` | Conversion friction, clarity, trust, and experiment hypotheses. |
| `copywriting` | Marketing copy and focused edits grounded in brand voice and verifiable claims. |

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

Extract Taste runs its bundled `measure.mjs` with Node and a headless Chromium.
`CHROME_PATH` still takes precedence; otherwise the packaged, unwrapped Brave
binary is used so the Home Manager wrapper's forced dark mode and user profile
do not affect measurements. Its sibling `create-canvas` skill is not installed;
the link points to the pinned upstream revision.

The six marketing skills come from [Marketing Skills](https://github.com/coreyhaines31/marketingskills).
The catalog uses a revision- and content-hash-pinned sparse Git checkout in
`modules/home/codex/default.nix`, including each selected skill directory and
the MIT license. No npm skill installer, marketing CLI, MCP server or third-party
account is added. Use `product-marketing` on demand to create or maintain the
project's `.agents/product-marketing.md`; other marketing skills read it when
available. Adapt SaaS-oriented examples to the project's actual business and
verify proposed SEO and conversion improvements against available evidence.
Update the fetch revision and recursive hash together when refreshing the
marketing skills, and run the same checks below.

The official sources are [Svelte AI tools](https://github.com/sveltejs/ai-tools)
and [Cloudflare Skills](https://github.com/cloudflare/skills), locked in
`flake.lock`. Update the two inputs deliberately, then run the `codex-skills`
and `host-configuration-contracts` checks. Activate the Home Manager generation
through the normal host rebuild to make catalog changes available locally.
