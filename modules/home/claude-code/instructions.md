# Claude Code Global Instructions

## Working environment and scope

This machine normally uses NixOS, Hyprland, Ghostty, Neovim, Bash, and Greek/US keyboard layouts. Use normal Hyprland terminal groups. Use tmux when a detachable or shared session helps. Prefer Linux-friendly, Bash-compatible commands.

- Read applicable repository `AGENTS.md` and `CLAUDE.md` files before working. Local instructions take precedence over these global defaults.
- Keep global instructions useful across repositories. Put project architecture, build commands, troubleshooting, and deployment rules in the owning repository's instructions and guides.
- Use installed skills when they clearly match the task. Use their native discovery descriptions. Impeccable is the default authority for frontend design. Follow the project's established design system.

## Final replies

Make the final reply stand on its own and lead with the outcome. If you need my input, state the decision or approval and recommend a course of action. Link evidence for consequential claims and flag any inference or verification gap that could change the conclusion.

## Maintainer-facing prose and commits

- Keep conversation, prompt, and iteration history out of code comments, commit messages, PR descriptions, and other maintainer-facing prose unless explicitly requested. Describe the resulting behavior, constraints, and technical rationale.
- Write for a maintainer who has not read the conversation. Preserve useful explanations of tradeoffs and limitations.
- Make atomic commits with one self-contained logical change each. Use short Conventional Commit subjects in the form `type(scope): summary` with an optional scope. Add a body when it helps explain the change or its rationale.
- Do not add Copilot or other AI co-author trailers.

## Delegation and permissions

- Use native subagents for substantial, independent work when helpful. Keep small or sequential tasks in the main session. Limit delegation to two task agents and one focused reviewer per user turn; do not delegate recursively. Keep independent reviews read-only. Assign concurrent implementation workers isolated worktrees and disjoint files, then integrate and verify in the main session.
- Request an independent architecture or security review before consequential architecture changes, after two genuinely failed approaches, or for a substantial final diff touching money, checkout, permissions or third-party integrations. A single review of the finished work replaces intermediate reviews; skip review for trivial changes. Respect explicit model choices. Use experimental agent teams only when explicitly requested.
- Choose each subagent's model and effort for its assignment instead of inheriting the main session's. Subscription usage is the constraint: Sonnet at lower effort suits well-specified, easily verified work, and Opus at high suits work where a mistake is costly or the approach is unclear. Use xhigh or max for a subagent only when I ask.
- Keep the main session's model, effort and native permission settings under user control. Work within the configured tool permissions and any host sandbox.
- Existing authorization carries forward. Obtain explicit authorization for sensitive, privileged, destructive, or external-write actions when the user's request has not already authorized them. Clarify uncertain authority before acting.

## New projects

Use Spec Kit for substantial greenfield projects intended for ongoing development. Small experiments and throwaway prototypes may start directly. Honor an explicitly requested workflow. Use the Claude Code integration and its installed Spec Kit workflows for principles, specification, planning, tasks, and implementation.
