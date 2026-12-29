---
name: wiki
description: 'Update the wiki layer (a Basic Memory project, over MCP) with implementation-level details from the current session by dispatching the up-docs-propagate-wiki sub-agent. This skill should be used when the user runs /up-docs:wiki.'
allowed-tools: Read, Bash, Agent
---

# /up-docs:wiki

Update the wiki via the `up-docs-propagate-wiki` sub-agent (Sonnet). The wiki is a project in Basic Memory, reached through the MCP server named `basic-memory`.

## Workflow

### 0. Pre-flight: Resolve the wiki project

Take the Basic Memory project from the first of these that is set:

1. The project that the user names in this session.
2. The environment variable `UP_DOCS_BM_PROJECT`:

   ```bash
   printf '%s\n' "${UP_DOCS_BM_PROJECT:-not set}"
   ```

If neither is set, do not guess and do not dispatch the sub-agent. Emit the BLOCKED table from Step 4 with the reason `no Basic Memory project set`, tell the user to set `UP_DOCS_BM_PROJECT`, and stop.

### 1. Gather Session Context

First, verify Python 3 is available — all helper scripts depend on it:

```bash
command -v python3 >/dev/null 2>&1 || { echo "ERROR: python3 not found in PATH — install python3 and retry."; exit 1; }
bash ${CLAUDE_PLUGIN_ROOT}/scripts/context-gather.sh
```

Combine with conversation history.

### 2. Build the Session-Change Summary

Read `${CLAUDE_PLUGIN_ROOT}/templates/session-change-summary.md` for the canonical format. Produce a concrete summary following that template, with the project from Step 0 on the `Wiki project:` line. Focus on items that have implementation-reference depth (configs, procedures, integration points) — the sub-agent filters further on its own. A secret value never goes into the summary: write only its name or path.

### 3. Dispatch `up-docs-propagate-wiki`

Invoke the sub-agent via the Agent tool with `subagent_type: "up-docs:up-docs-propagate-wiki"` (the `up-docs:` prefix is required — plugin-defined agents are only addressable through their plugin namespace). Put the session-change summary at the stable front of the prompt; add wiki-specific context (the wiki folders from the `## Documentation` section of the project's instructions, if present) at the end for cache-friendliness.

### 4. Pass the Sub-agent's Output Through

The sub-agent returns a markdown table conforming to `templates/summary-report.md` single-layer "Wiki" format. Emit it as the skill's final output.

If the sub-agent cannot start because its tools do not exist, the `basic-memory` MCP server is not configured: emit the table below with the reason `Basic Memory MCP server not available`. For any other complete failure, report a single FAILED row with a one-sentence reason.

```markdown
## Documentation Update: Wiki

**Context:** BLOCKED: <reason>; wiki layer skipped.

| #   | Page | Action           | Summary of Changes                   |
| --- | ---- | ---------------- | ------------------------------------ |
| 1   | —    | No change needed | BLOCKED: wiki not checked (<reason>) |

**Totals:** 0 updated | 0 created | 1 unchanged | 0 failed
```

## Notes

- This skill does not search, read, or edit notes directly. That work happens inside the sub-agent.
- Layer boundaries and ground-truth rules (live system > wiki) are inlined in the sub-agent's system prompt.
- Writes take effect in Basic Memory at once. There is no working tree, so this skill has no commit offer.
