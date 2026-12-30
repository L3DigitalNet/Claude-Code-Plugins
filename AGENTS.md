# Agent instructions for Claude-Code-Plugins

**Session state:** Agent Handoff SessionStart injects `docs/handoff/state.md`; do not reread it when injected. Then use this file and `docs/handoff/conventions.md`.

**Full conventions reference:** [`docs/handoff/conventions.md`](docs/handoff/conventions.md) - LLM-targeted pattern library. Every convention follows the six-field schema (Applies-when / Rule / Code / Why / Sources / Related) with a Quick Reference table at the top for O(1) lookup. Do not introduce new patterns without checking conventions first.

**Detailed review workflows:** [AGENTS.reviews.md](AGENTS.reviews.md) - read this only for review-related tasks (review planning, review sweeps, code/security/test/etc. reviews). The verbose per-review routing, defaults, and orchestrator notes live there.

## Document layout (read on demand)

- `docs/handoff/deployed.md`: deployment truth and what remains
- `docs/handoff/architecture.md`: repo structure, plugin design principles, marketplace schema
- `docs/handoff/credentials.md`: credential surfaces
- `docs/handoff/sessions/`: monthly session logs (grep by date)
- `docs/handoff/bugs/`: one file per bug (grep by service or tag)
- `docs/handoff/specs-plans.md`: pointer into `docs/plans/`
- `plugins/<plugin>/tests/`: per-plugin tests (frameworks by language per `docs/handoff/conventions.md` TEST-001)

## Repo Purpose

Plugin authoring and release workspace for Claude Code / Codex plugins.

## Key Rules

- Treat the design specs indexed in `docs/handoff/specs-plans.md` (stored under `docs/plans/`, `docs/research/`, and `docs/superpowers/{specs,plans}/`) as the architectural source of truth for plugin behavior; the marketplace schema lives in `docs/handoff/architecture.md`.
- Keep `.claude-plugin/plugin.json`, plugin folders, command wiring, and marketplace metadata in sync.
- Validate substantive plugin changes with the plugin test harness before wrapping up.
- Preserve documented enforcement layers, hooks, and release expectations when refactoring.
- **Branch workflow:** direct commit to `main`. No `testing` branch — that convention was retired 2026-05-07. Plugin releases are manual: bump `plugin.json` and the matching `.claude-plugin/marketplace.json` entry, commit, tag `<name>/vX.Y.Z`, push, and `gh release create`. See [BRANCH_PROTECTION.md](BRANCH_PROTECTION.md).

## Markdown Tooling Exceptions

The managed Markdown block below owns the commands. [ADR-0001](docs/adr/adr-0001-prettier-jsts-scope.md) records this repository's two exceptions to the standard:

- `.prettierignore` keeps JavaScript and TypeScript source out of Prettier; each sub-project's own toolchain owns it.
- `.markdownlint.json` sets MD060 to `{ "style": "leading_and_trailing", "aligned_delimiter": false }`, the style that matches Prettier's empty table cells.

Fix the Markdown instead of disabling a rule. Do not edit `.prettierrc.json` or `.markdownlint.json` to get past a check without an ADR.

<!-- prettier-ignore-start -->

<!-- BEGIN project-standards:agent-handoff -->
<!-- markdownlint-disable MD025 -->
# Agent Handoff

SessionStart injects the handoff state; do not reread it. If a session starts without it, read `docs/handoff/state.md`. Use the repo-local `agent-handoff` skill at closeout and when recording durable facts. Keep project knowledge inside this repository and store credential references only, never values.
<!-- markdownlint-enable MD025 -->
<!-- END project-standards:agent-handoff -->

<!-- prettier-ignore-end -->

<!-- prettier-ignore-start -->

<!-- BEGIN project-standards:markdown-tooling -->
<!-- markdownlint-disable MD025 -->
# Markdown and structured-text tooling

After changing Markdown, JSON, YAML, or any other file it covers, run `node .standards/packages/markdown-tooling/check.mjs` before claiming completion; `--fix` applies Prettier. Never run Prettier or markdownlint directly, and do not add overlapping tools.
<!-- markdownlint-enable MD025 -->
<!-- END project-standards:markdown-tooling -->

<!-- prettier-ignore-end -->
