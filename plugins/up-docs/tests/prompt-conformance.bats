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

# The tools field as sorted lines. The names stay fully qualified: an agent only gets
# a tool whose whole name is right, so a stripped comparison would hide a wrong server.
tool_list() { frontmatter_field "$1" tools | tr ',' '\n' | tr -d ' ' | LC_ALL=C sort; }

@test "propagate-wiki has exactly these tools (0.14.0)" {
  # Each tool that is absent is a guarantee: no Bash means no SSH fallback, and no
  # delete or move tool means the agent cannot lose a note.
  expected="mcp__basic-memory__bm_context
mcp__basic-memory__bm_edit
mcp__basic-memory__bm_find
mcp__basic-memory__bm_list
mcp__basic-memory__bm_read
mcp__basic-memory__bm_search
mcp__basic-memory__bm_write"
  diff <(echo "$expected") <(tool_list "$PROPAGATE_WIKI")
}

@test "audit-drift has exactly these tools, none of which writes to a wiki or Notion (0.14.0)" {
  expected="Bash
Glob
Grep
Read
WebFetch
mcp__basic-memory__bm_context
mcp__basic-memory__bm_find
mcp__basic-memory__bm_list
mcp__basic-memory__bm_read
mcp__basic-memory__bm_search
mcp__plugin_Notion_notion__notion-fetch
mcp__plugin_Notion_notion__notion-search"
  diff <(echo "$expected") <(tool_list "$AUDIT_DRIFT")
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

# ── Protected rules ──
# One test per rule, on the sentence that states it, so that a failure names the
# rule that went missing.
SUMMARY="$PLUGIN_ROOT/templates/session-change-summary.md"
DRIFT_TEMPLATE="$PLUGIN_ROOT/templates/drift-finding.md"
DRIFT_SKILL="$PLUGIN_ROOT/skills/drift/SKILL.md"

@test "propagate-wiki edits before it creates (0.14.0)" {
  grep -qF -- '**Edit before create.** Extend the matching note.' "$PROPAGATE_WIKI"
}

@test "propagate-wiki guards each edit with a checksum (0.14.0)" {
  grep -qF -- 'Pass `expected_checksum` on every `bm_edit`' "$PROPAGATE_WIKI"
}

@test "propagate-wiki never deletes (0.14.0)" {
  grep -qF -- 'Do not delete, move or empty a note.' "$PROPAGATE_WIKI"
}

@test "propagate-wiki writes no secret values (0.14.0)" {
  grep -qF -- 'If the summary holds a secret value, leave it out of every call' "$PROPAGATE_WIKI"
}

@test "propagate-wiki never overwrites (0.14.0)" {
  grep -qF -- 'Never use its overwrite option' "$PROPAGATE_WIKI"
}

@test "propagate-wiki stays within the summary (0.14.0)" {
  grep -qF -- 'Only act on items in the session-change summary.' "$PROPAGATE_WIKI"
}

@test "propagate-wiki checks the topic after a create collision (0.14.0)" {
  grep -qF -- 'Use `bm_edit` only if it covers the same topic.' "$PROPAGATE_WIKI"
}

@test "propagate-wiki reads before it retries an unclear write (0.14.0)" {
  grep -qF -- 'first read the section or the note: if your change is there, count it as done' "$PROPAGATE_WIKI"
}

@test "propagate-wiki reports an unreadable result as unknown (0.14.0)" {
  grep -qF -- 'with "outcome unknown" if you still can'\''t confirm it; never call the note unmodified' "$PROPAGATE_WIKI"
}

@test "propagate-wiki acts only on items tagged wiki (0.14.0)" {
  grep -qF -- 'act only on the items that name `wiki`' "$PROPAGATE_WIKI"
}

@test "propagate-notion acts only on items tagged notion (0.14.0)" {
  grep -qF -- 'act only on the items that name `notion`' "$PLUGIN_ROOT/agents/up-docs-propagate-notion.md"
}

@test "propagate-repo acts only on items tagged repo (0.14.0)" {
  grep -qF -- 'act only on the items that name `repo`' "$PROPAGATE_REPO"
}

@test "propagate-repo's mandatory audit covers the whole session (0.14.0)" {
  grep -qF -- 'it covers the whole session' "$PROPAGATE_REPO"
}

@test "all-skill writes the tags where the agents read them (0.14.0)" {
  grep -qF -- 'on its `Layers:` line' "$ALL_SKILL"
}

@test "the summary template has the Layers line (0.14.0)" {
  grep -qF -- '- **Layers:** <' "$SUMMARY"
}

@test "audit-drift never uses a secret in a query, finding or evidence (0.14.0)" {
  grep -qF -- 'never use a value that looks like a secret (password, token, key) in a query, a finding or evidence' "$AUDIT_DRIFT"
}

@test "audit-drift does not extract secrets as search terms (0.14.0)" {
  grep -qF -- 'Never extract a value that looks like a secret' "$AUDIT_DRIFT"
}

@test "audit-drift skips the wiki on any failed probe (0.14.0)" {
  grep -qF -- 'the server refuses the login or does not know the project, or the probe fails for any other reason' "$AUDIT_DRIFT"
}

@test "audit-drift skips the wiki on an empty project (0.14.0)" {
  grep -qF -- 'If the line is missing, empty or' "$AUDIT_DRIFT"
}

@test "audit-drift reports a failure during the run as partial (0.14.0)" {
  grep -qF -- 'write `wiki PARTIAL: <reason>; not checked:' "$AUDIT_DRIFT"
}

@test "audit-drift keeps confirmed findings when the server fails (0.14.0)" {
  grep -qF -- 'keep the findings that you have confirmed' "$AUDIT_DRIFT"
}

@test "audit-drift always emits the coverage line (0.14.0)" {
  grep -qF -- 'Always emit the coverage line.' "$AUDIT_DRIFT"
}

@test "audit-drift does not call an incomplete audit clean (0.14.0)" {
  grep -qF -- 'Never call that result clean.' "$AUDIT_DRIFT"
}

@test "audit-drift starts from the requested scope without session changes (0.14.0)" {
  grep -qF -- 'pass 1 lists that scope' "$AUDIT_DRIFT"
}

@test "drift-skill does not invent changes (0.14.0)" {
  grep -qF -- 'Do not invent items' "$DRIFT_SKILL"
}

@test "drift-finding template has the coverage line (0.14.0)" {
  grep -qF -- 'The coverage line is always present.' "$DRIFT_TEMPLATE"
}

@test "audit-drift has the evidence rule in its discipline block (0.14.0)" {
  grep -qF -- '**The one evidence rule.** No qualifying Bash output means `confidence: "unverifiable"` and `evidence: null`.' "$AUDIT_DRIFT"
}

@test "audit-drift repeats the evidence rule in its output format (0.14.0)" {
  grep -qF -- 'Confidence enum: `"high" | "medium" | "low" | "unverifiable"`. No qualifying Bash output means `confidence: "unverifiable"` and `evidence: null`.' "$AUDIT_DRIFT"
}

@test "drift-finding template has the same evidence rule (0.14.0)" {
  grep -qF -- 'No qualifying Bash output means `confidence: "unverifiable"` and `evidence: null`.' "$DRIFT_TEMPLATE"
}

@test "audit-drift applies the evidence rule to successful MCP checks (0.14.0)" {
  grep -qF -- 'has no qualifying Bash output, also when every call succeeded' "$AUDIT_DRIFT"
}

@test "all-skill keeps a table with FAILED rows complete (0.14.0)" {
  grep -qF -- 'keep the whole table: all rows and the totals' "$ALL_SKILL"
}

@test "all-skill calls a mixed result partial (0.14.0)" {
  grep -qF -- '— partial: N written, N failed` when at least one row is Created or Updated' "$ALL_SKILL"
}

@test "all-skill says not updated only when nothing was written (0.14.0)" {
  grep -qF -- 'only when nothing was written' "$ALL_SKILL"
}

@test "all-skill reports an unknown outcome as unknown (0.14.0)" {
  grep -qF -- '— outcome unknown: <reason>`' "$ALL_SKILL"
}

@test "the summary template keeps secret values out of the summary (0.14.0)" {
  grep -qF -- 'A secret value never goes into the summary: write only its name or path.' "$SUMMARY"
}

@test "all-skill keeps secret values out of the summary (0.14.0)" {
  grep -qF -- 'A secret value never goes into the summary: write only its name or path.' "$ALL_SKILL"
}

@test "wiki-skill keeps secret values out of the summary (0.14.0)" {
  grep -qF -- 'A secret value never goes into the summary: write only its name or path.' "$PLUGIN_ROOT/skills/wiki/SKILL.md"
}

@test "repo-skill keeps secret values out of the summary (0.14.0)" {
  grep -qF -- 'A secret value never goes into the summary: write only its name or path.' "$PLUGIN_ROOT/skills/repo/SKILL.md"
}

@test "notion-skill keeps secret values out of the summary (0.14.0)" {
  grep -qF -- 'A secret value never goes into the summary: write only its name or path.' "$PLUGIN_ROOT/skills/notion/SKILL.md"
}

@test "drift-skill keeps secret values out of the summary (0.14.0)" {
  grep -qF -- 'A secret value never goes into the summary: write only its name or path.' "$DRIFT_SKILL"
}

@test "all-skill passes the coverage line on (0.14.0)" {
  grep -qF -- '`**Coverage:**` line' "$ALL_SKILL"
}

@test "all-skill does not call an incomplete audit clean (0.14.0)" {
  grep -qF -- 'name what was not checked and do not call the audit clean' "$ALL_SKILL"
}

@test "drift-skill passes the coverage line on (0.14.0)" {
  grep -qF -- '`**Coverage:**` line' "$DRIFT_SKILL"
}

@test "drift-skill does not call an incomplete audit clean (0.14.0)" {
  grep -qF -- 'name what was not checked and do not call the audit clean' "$DRIFT_SKILL"
}

PROPAGATE_NOTION="$PLUGIN_ROOT/agents/up-docs-propagate-notion.md"

@test "all-skill always sends repo the complete tagged summary (0.14.0)" {
  grep -qF -- 'It always gets the complete tagged summary, also with zero routed items' "$ALL_SKILL"
}

@test "propagate-notion searches only for the selected items (0.14.0)" {
  grep -qF -- 'for each extractable name in the selected items' "$PROPAGATE_NOTION"
}

@test "propagate-notion edits only for the selected items (0.14.0)" {
  grep -qF -- '3. For each selected item' "$PROPAGATE_NOTION"
}

@test "propagate-repo edits only for the selected items (0.14.0)" {
  grep -qF -- '5. For each remaining selected item' "$PROPAGATE_REPO"
}

@test "propagate-wiki uses BLOCKED in the pre-flight only (0.14.0)" {
  grep -qF -- 'BLOCKED is a pre-flight result only' "$PROPAGATE_WIKI"
}

@test "propagate-wiki gives each write its own row (0.14.0)" {
  grep -qF -- 'Give each write its own row' "$PROPAGATE_WIKI"
}

@test "propagate-notion gives each write its own row (0.14.0)" {
  grep -qF -- 'Give each write its own row' "$PROPAGATE_NOTION"
}

@test "summary-report template counts rows, not pages (0.14.0)" {
  grep -qF -- 'one page can have an Updated and a FAILED row; totals count rows' "$PLUGIN_ROOT/templates/summary-report.md"
}

@test "propagate-wiki has one retry per operation (0.14.0)" {
  grep -qF -- 'each operation has one retry in total' "$PROPAGATE_WIKI"
}

@test "propagate-wiki reads once more after an unclear retry (0.14.0)" {
  grep -qF -- 'After an unclear retry, read once more.' "$PROPAGATE_WIKI"
}

@test "propagate-notion has one retry per operation (0.14.0)" {
  grep -qF -- 'operation has one retry in total' "$PROPAGATE_NOTION"
}

@test "propagate-notion fetches before it retries an unclear write (0.14.0)" {
  grep -qF -- 'first fetch the page, or for a create its parent' "$PROPAGATE_NOTION"
}

@test "propagate-notion fetches once more after an unclear retry (0.14.0)" {
  grep -qF -- 'After an unclear retry, fetch once more.' "$PROPAGATE_NOTION"
}

@test "propagate-notion reports an unconfirmed write as unknown (0.14.0)" {
  grep -qF -- 'with "outcome unknown" if you still' "$PROPAGATE_NOTION"
}

@test "audit-drift has a variable coverage state for each layer (0.14.0)" {
  grep -qF -- '**Coverage:** repo <state> | wiki <state> | notion <state>' "$AUDIT_DRIFT"
}

@test "audit-drift can report the repo as blocked or partial (0.14.0)" {
  grep -qF -- 'The same holds for the repo and Notion: BLOCKED if' "$AUDIT_DRIFT"
}

@test "all-skill says no drift only with zero findings (0.14.0)" {
  grep -qF -- 'Only with zero findings, add that no drift was found' "$ALL_SKILL"
}

@test "drift-skill says no drift only with zero findings (0.14.0)" {
  grep -qF -- 'Only with zero findings, add that no drift was found' "$DRIFT_SKILL"
}

@test "audit-drift lists the scope after the probe (0.14.0)" {
  grep -qF -- 'with `bm_find` or `bm_list` after the probe' "$AUDIT_DRIFT"
}

@test "audit-drift limits every pass to the requested scope (0.14.0)" {
  grep -qF -- 'A requested scope limits every pass' "$AUDIT_DRIFT"
}

@test "audit-drift limits the narrowed passes to the requested scope (0.14.0)" {
  grep -qF -- 'A requested scope limits this union too.' "$AUDIT_DRIFT"
}

@test "audit-drift does not audit a link target outside the scope (0.14.0)" {
  grep -qF -- 'but do not audit that note' "$AUDIT_DRIFT"
}

@test "audit-drift keeps an SSH failure a failure (0.14.0)" {
  grep -qF -- 'An SSH failure (255) stays a failure' "$AUDIT_DRIFT"
}

@test "audit-drift does not take a helper error for live state (0.14.0)" {
  grep -qF -- 'from server-inspect.sh does not prove live state' "$AUDIT_DRIFT"
}

@test "every item in the summary template has a Layers line (0.14.0)" {
  areas=$(grep -c '^- \*\*Affected area:' "$SUMMARY")
  [ "$areas" -ge 2 ]
  [ "$(grep -c '^- \*\*Layers:' "$SUMMARY")" -eq "$areas" ]
}

@test "every example item of a propagator has a Layers line (0.14.0)" {
  for f in "$PROPAGATE_REPO" "$PROPAGATE_WIKI" "$PROPAGATE_NOTION"; do
    areas=$(grep -c '^     - Affected area:' "$f")
    [ "$areas" -ge 4 ]
    [ "$(grep -A1 '^     - Affected area:' "$f" | grep -c '^     - Layers:')" -eq "$areas" ]
  done
}

@test "no skill sends an agent an empty summary (0.14.0)" {
  run grep -rn 'explicitly empty summary' "$PLUGIN_ROOT/skills" "$PLUGIN_ROOT/agents"
  [ "$status" -eq 1 ]
}

@test "no prompt allows a low-confidence finding without evidence (0.14.0)" {
  # validate_output.py rejects null evidence for every confidence but unverifiable.
  run grep -nE 'leave `evidence` empty|`evidence` MAY be|smells wrong' "$AUDIT_DRIFT" "$DRIFT_TEMPLATE"
  echo "$output"
  [ "$status" -eq 1 ]
}

@test "the evidence transcript records Bash calls only (0.14.0)" {
  # The reason for the evidence rule: a wider matcher would make MCP output qualify.
  grep -qF '"matcher": "Bash"' "$PLUGIN_ROOT/hooks/hooks.json"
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

@test "audit-drift layout check: failures are readable evidence, absent only when absent (0.14.0)" {
  # Runs the command as written in the agent, with a validator that finds a problem.
  cmd=$(grep -E '^ +(AGC=|if \[ -x "\$AGC")' "$AUDIT_DRIFT")
  [ "$(wc -l <<<"$cmd")" -eq 2 ]
  home="$BATS_TEST_TMPDIR/home"
  run env HOME="$home" bash -c "$cmd"
  [ "$status" -eq 0 ]
  [[ "$output" == *"validator absent"* ]]
  validator="$home/$(grep -oE 'projects/[^"]+' <<<"$cmd" | head -1)"
  mkdir -p "$(dirname "$validator")"
  printf '#!/bin/bash\necho "FAIL: sample check"; exit 1\n' > "$validator"
  chmod +x "$validator"
  run env HOME="$home" bash -c "$cmd"
  [ "$status" -eq 0 ]
  [ "$output" = "FAIL: sample check" ]
}
