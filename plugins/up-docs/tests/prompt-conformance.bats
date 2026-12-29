#!/usr/bin/env bats
# prompt-conformance.bats — assert agent prompts stay aligned with Agent Handoff
# System v3. These are grep-level guards: when the spec advances, a stale prompt
# fails here loudly instead of shipping non-conformant propagator output (Bug #6).
bats_require_minimum_version 1.5.0
PLUGIN_ROOT="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
PROPAGATE_REPO="$PLUGIN_ROOT/agents/up-docs-propagate-repo.md"

@test "propagate-repo AGENTS.md remediation cites all three handoff-v3 lines" {
  run grep -F 'Full conventions reference:' "$PROPAGATE_REPO"
  [ "$status" -eq 0 ]
  run grep -F 'Detailed review workflows:' "$PROPAGATE_REPO"
  [ "$status" -eq 0 ]
}

@test "propagate-repo bug-body template includes Cause, Fix, and Lesson" {
  for h in '## Cause' '## Fix' '## Lesson'; do
    run grep -F "$h" "$PROPAGATE_REPO"
    [ "$status" -eq 0 ]
  done
}

@test "drift-finding template layer enum stays in sync with the audit schema (layout)" {
  # validate_output.py Finding.layer accepts 'layout'; the output-contract
  # template the auditor cites must list it too, or the two specs drift (Bug #6).
  run grep -F '"layout"' "$PLUGIN_ROOT/templates/drift-finding.md"
  [ "$status" -eq 0 ]
}

@test "propagate-repo audits for retired V1/V2 layout-detection language" {
  # v0.9.1: the propagator must EXPLICITLY scan AGENTS.md/AGENTS.reviews.md (prose
  # conditionals) and conventions.md (version labels) for pre-v3 layout-detection
  # language, so the relabel is reliable rather than luck-of-the-Haiku-draw — the
  # /up-docs:repo run that shipped v0.9.0 missed exactly these stragglers.
  run grep -iF 'retired V1/V2 layout-detection' "$PROPAGATE_REPO"
  [ "$status" -eq 0 ]
  run grep -iF 'retired handoff-version label' "$PROPAGATE_REPO"
  [ "$status" -eq 0 ]
}

AUDIT_DRIFT="$PLUGIN_ROOT/agents/up-docs-audit-drift.md"

@test "audit-drift narrows pass N+1 to prior-pass touched_pages + one-hop related" {
  run grep -iF 'touched_pages' "$AUDIT_DRIFT"
  [ "$status" -eq 0 ]
  run grep -iF 'one-hop' "$AUDIT_DRIFT"
  [ "$status" -eq 0 ]
  run grep -iF 'pass 1' "$AUDIT_DRIFT"
  [ "$status" -eq 0 ]
}

@test "convergence-tracking defers the narrowing rule to the auditor task step" {
  run grep -iF 'touched_pages' "$PLUGIN_ROOT/skills/drift/references/convergence-tracking.md"
  [ "$status" -eq 0 ]
}

# Behavioral check (manual): a repo-only routed summary must dispatch NO wiki/notion Agent call while the auditor still covers all three layers. Verified by transcript inspection on the next /up-docs:all run.
ALL_SKILL="$PLUGIN_ROOT/skills/all/SKILL.md"

@test "all-skill has a routing matrix with a fail-open ambiguous rule" {
  run grep -iF 'Routing matrix' "$ALL_SKILL"
  [ "$status" -eq 0 ]
  run grep -iF 'ambiguous' "$ALL_SKILL"
  [ "$status" -eq 0 ]
  run grep -iF 'all candidate layers' "$ALL_SKILL"
  [ "$status" -eq 0 ]
}

@test "all-skill dispatches only propagators with routed items and logs skips" {
  run grep -iF 'only the propagators with' "$ALL_SKILL"
  [ "$status" -eq 0 ]
  run grep -iF 'skipped (0 items routed' "$ALL_SKILL"
  [ "$status" -eq 0 ]
}

@test "all-skill always dispatches the repo propagator (session-end handoff guarantee)" {
  # The handoff guarantee (state.md row, conventions.md audit, session-log append)
  # lives in the repo propagator's mandatory audit. A wiki/notion-only routed
  # session must still dispatch it, or state.md/conventions.md are never touched.
  run grep -iF 'repo propagator is ALWAYS dispatched' "$ALL_SKILL"
  [ "$status" -eq 0 ]
  run grep -iF 'applies only to' "$ALL_SKILL"
  [ "$status" -eq 0 ]
  # the post-propagation template depends on the repo table always existing
  run grep -iF 'always dispatched' "$POST_PROP"
  [ "$status" -eq 0 ]
}

@test "audit still covers all layers even when a propagator is skipped" {
  run grep -iF 'audits all three layers' "$ALL_SKILL"
  [ "$status" -eq 0 ]
}

@test "routing fixtures cover the system-of-record edge cases (CR-002/003)" {
  F="$PLUGIN_ROOT/tests/fixtures/routing-cases.md"
  [ -f "$F" ]
  run grep -iF 'Secrets service listener rebind' "$F"; [ "$status" -eq 0 ]
  run grep -iF 'Secret VALUE' "$F"; [ "$status" -eq 0 ]
  run grep -iF 'Ambiguous' "$F"; [ "$status" -eq 0 ]
}

POST_PROP="$PLUGIN_ROOT/templates/post-propagation-steps.md"

@test "post-propagation part (c) is consent-gated, baseline-safe, no-push" {
  run grep -iF 'commit-candidates.sh' "$POST_PROP"
  [ "$status" -eq 0 ]
  run grep -iF 'changed since baseline' "$POST_PROP"
  [ "$status" -eq 0 ]
  run grep -iF 'per-path' "$POST_PROP"
  [ "$status" -eq 0 ]
  run grep -iF 're-check' "$POST_PROP"
  [ "$status" -eq 0 ]
  run grep -iF 'fingerprint' "$POST_PROP"
  [ "$status" -eq 0 ]
  run grep -iF 'no-index' "$POST_PROP"   # untracked candidate content disclosure (CR-001)
  [ "$status" -eq 0 ]
  run grep -iF 'never push' "$POST_PROP"
  [ "$status" -eq 0 ]
}

@test "repo-skill also captures a pre-propagation baseline (CR-NEW-003)" {
  run grep -iF 'commit-candidates.sh snapshot' "$PLUGIN_ROOT/skills/repo/SKILL.md"
  [ "$status" -eq 0 ]
}

@test "post-propagation commit offer degrades to report-only when non-interactive" {
  run grep -iF 'non-interactive' "$POST_PROP"
  [ "$status" -eq 0 ]
  run grep -iF 'commit nothing' "$POST_PROP"
  [ "$status" -eq 0 ]
}

@test "all-skill captures a pre-propagation baseline for committable repos" {
  run grep -iF 'commit-candidates.sh snapshot' "$PLUGIN_ROOT/skills/all/SKILL.md"
  [ "$status" -eq 0 ]
}

@test "skills surface the part (c) commit offer in their post-propagation dispatch (not silently skipped)" {
  run grep -iF 'Commit offer (part (c))' "$ALL_SKILL"
  [ "$status" -eq 0 ]
  run grep -iF 'Commit offer (part (c))' "$PLUGIN_ROOT/skills/repo/SKILL.md"
  [ "$status" -eq 0 ]
  # The wiki layer has no working tree since 0.14.0, so a wiki commit offer
  # would have nothing to act on.
  run grep -iF 'commit-candidates.sh' "$PLUGIN_ROOT/skills/wiki/SKILL.md"
  [ "$status" -eq 1 ]
  run grep -F 'BASELINE_WIKI' "$ALL_SKILL" "$POST_PROP" "$PLUGIN_ROOT/skills/wiki/SKILL.md"
  [ "$status" -eq 1 ]
}

@test "convergence-tracking reference is audit-only (no fix-applying loop)" {
  # The 0.10 read-only redesign made the auditor never fix; the reference file
  # kept Outline-era apply_fixes language until the 2026-06-12 review caught it.
  CT="$PLUGIN_ROOT/skills/drift/references/convergence-tracking.md"
  run grep -F 'apply_fixes' "$CT"
  [ "$status" -ne 0 ]
  run grep -iF 'Changes applied' "$CT"
  [ "$status" -ne 0 ]
  run grep -iF 'read-only' "$CT"
  [ "$status" -eq 0 ]
}

@test "audit-drift instructs start-phase before pass 1 (record-iteration hard-fails otherwise)" {
  run grep -F 'start-phase' "$AUDIT_DRIFT"
  [ "$status" -eq 0 ]
  # the reference file documents the same call sequence
  run grep -F 'start-phase' "$PLUGIN_ROOT/skills/drift/references/convergence-tracking.md"
  [ "$status" -eq 0 ]
}

PROPAGATE_WIKI="$PLUGIN_ROOT/agents/up-docs-propagate-wiki.md"

# The value of a one-line frontmatter field, e.g. `tools:`.
frontmatter_field() { sed -n "s/^$2:[[:space:]]*//p" "$1" | head -1; }

@test "propagate-wiki has exactly the Basic Memory tools it needs (0.14.0)" {
  # An exact list, because each tool that is absent is a guarantee: no Bash means
  # no SSH fallback, and no delete or move tool means the agent cannot lose a note.
  expected="bm_context bm_edit bm_find bm_list bm_read bm_search bm_write"
  actual=$(frontmatter_field "$PROPAGATE_WIKI" tools | tr -d ' ' | tr ',' '\n' \
    | sed 's/^mcp__basic-memory__//' | sort | paste -sd' ')
  [ "$actual" = "$expected" ]
}

@test "audit-drift has the read-only Basic Memory tools and no writing one (0.14.0)" {
  tools=$(frontmatter_field "$AUDIT_DRIFT" tools)
  for t in bm_search bm_find bm_list bm_read bm_context; do
    [[ "$tools" == *"mcp__basic-memory__$t"* ]] || { echo "missing: $t"; return 1; }
  done
  run grep -oE 'mcp__basic-memory__bm_(write|edit|delete|move)' "$AUDIT_DRIFT"
  [ "$status" -eq 1 ]
}

@test "wiki project comes from the summary or UP_DOCS_BM_PROJECT, in every entry point (0.14.0)" {
  for f in skills/all/SKILL.md skills/wiki/SKILL.md skills/drift/SKILL.md \
           templates/session-change-summary.md README.md; do
    run grep -F 'UP_DOCS_BM_PROJECT' "$PLUGIN_ROOT/$f"
    [ "$status" -eq 0 ] || { echo "no setting in $f"; return 1; }
  done
  # The agents read the summary line, so its name must be the same on both sides.
  for f in templates/session-change-summary.md agents/up-docs-propagate-wiki.md \
           agents/up-docs-audit-drift.md skills/all/SKILL.md skills/wiki/SKILL.md \
           skills/drift/SKILL.md; do
    run grep -F 'Wiki project:' "$PLUGIN_ROOT/$f"
    [ "$status" -eq 0 ] || { echo "no 'Wiki project:' in $f"; return 1; }
  done
}

@test "a missing project or MCP server gives BLOCKED, not a guess (0.14.0)" {
  for f in agents/up-docs-propagate-wiki.md agents/up-docs-audit-drift.md \
           skills/all/SKILL.md skills/wiki/SKILL.md skills/drift/SKILL.md \
           templates/summary-report.md; do
    run grep -F 'BLOCKED' "$PLUGIN_ROOT/$f"
    [ "$status" -eq 0 ] || { echo "no BLOCKED in $f"; return 1; }
  done
  run grep -F 'Never guess a project' "$PROPAGATE_WIKI" "$AUDIT_DRIFT"
  [ "$status" -eq 0 ]
  [ "${#lines[@]}" -eq 2 ]
}

@test "propagate-wiki edits by preference, guards edits, never deletes or writes secrets (0.14.0)" {
  for rule in 'Edit before create' 'expected_checksum' 'Never delete' 'No secret values' \
              'Never use its overwrite option' 'Only act on items in the session-change summary'; do
    run grep -F "$rule" "$PROPAGATE_WIKI"
    [ "$status" -eq 0 ] || { echo "missing rule: $rule"; return 1; }
  done
}

@test "audit-drift keeps MCP-only wiki findings unverifiable (evidence transcript is Bash-only) (0.14.0)" {
  # verify_evidence_grounded.py matches evidence against captured Bash calls; an
  # MCP call written as evidence would be rejected as a fabrication.
  run grep -F 'holds Bash calls only, not MCP calls' "$AUDIT_DRIFT"
  [ "$status" -eq 0 ]
  run grep -F '"matcher": "Bash"' "$PLUGIN_ROOT/hooks/hooks.json"
  [ "$status" -eq 0 ]
}

@test "nothing in the plugin names internal hosts, guests, addresses or paths (0.14.0)" {
  # This repository is public, and real details have come in through examples
  # before. Examples use 192.0.2.x and names such as app-host. The patterns are
  # written with bracket expressions so that this file, which the search also
  # covers, does not match itself.
  old_wiki='ssh llm[-]wiki|/srv/work[s]paces|LLM_WIKI[_]|projects/llm[-]wiki'
  # RFC 1918 and the carrier-grade NAT range (RFC 6598), which overlay networks use.
  octet='[0-9]{1,3}'
  addresses="\\b(10\\.$octet|192\\.168|172\\.(1[6-9]|2[0-9]|3[01])|100\\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7]))\\.$octet\\.$octet\\b"
  containers='\b(CT|VM|LXC)[ -]?[0-9]{3}\b|\b(pct|qm) [a-z]+ [0-9]{3}\b'
  names='\bg[m]k\b|hetz[n]er|open[b]ao|kis[m]et|net[d]ata|her[m]es'
  home='/home/[a-z]|/Users/[a-z]'
  run grep -rnIiE --exclude-dir=.venv --exclude-dir=.pytest_cache --exclude-dir=__pycache__ \
    "$old_wiki|$addresses|$containers|$names|$home" "$PLUGIN_ROOT"
  echo "$output"
  # 1 is "no match"; 2 would be a grep error, which must not pass as clean.
  [ "$status" -eq 1 ]
}
