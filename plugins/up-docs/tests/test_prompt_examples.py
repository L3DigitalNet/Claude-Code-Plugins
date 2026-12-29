"""The auditor learns its output from worked examples, so each one must pass the
checks that validate_output.py and verify_evidence_grounded.py make on real reports."""
from __future__ import annotations

import json
import re
from pathlib import Path

import pytest

from validate_output import validate_auditor
from verify_evidence_grounded import verify

PROMPT = (Path(__file__).parent.parent / "agents" / "up-docs-audit-drift.md").read_text()


def report_of(finding: dict) -> dict:
    confidence = finding["confidence"]
    layers = dict.fromkeys(["repo", "wiki", "notion", "layout"], 0)
    return {
        "findings": [finding],
        "escalation": {"triggered": False, "reasons": []},
        "stats": {"total_findings": 1, "by_layer": {**layers, finding["layer"]: 1},
                  "high_confidence": int(confidence == "high"),
                  "unverifiable": int(confidence == "unverifiable"),
                  "destructive_fixes_required": int(finding["destructive_fix"])},
    }


def worked_examples() -> list[tuple[dict, str]]:
    """Return (report, audit step) for each example with JSON output."""
    result = []
    for example in re.findall(r"<example>.*?</example>", PROMPT, re.DOTALL):
        block = re.search(r"<finding_json>(.*?)</finding_json>", example, re.DOTALL)
        step = re.search(r"<audit_step>(.*?)</audit_step>", example, re.DOTALL)
        if block and step:
            payload = json.loads(re.sub(r"^\s*//.*$", "", block[1], flags=re.MULTILINE))
            result.append((payload if "findings" in payload else report_of(payload), step[1]))
    return result


EXAMPLES = worked_examples()
FORMAT_REPORT = json.loads(re.search(r"JSON block:\n\n```json\n(.*?)```", PROMPT, re.DOTALL)[1])


def test_the_examples_were_found():
    """Without this, a changed tag name would leave the tests below with no cases."""
    assert len(EXAMPLES) >= 6


@pytest.mark.parametrize("report", [r for r, _ in EXAMPLES] + [FORMAT_REPORT])
def test_example_passes_the_schema(report):
    validate_auditor(report)


@pytest.mark.parametrize("report, step", EXAMPLES)
def test_example_is_grounded_in_the_output_it_shows(tmp_path, report, step):
    """The transcript is what the example itself says: Run `command` → output."""
    calls = re.findall(r"Run `(.+?)` → (.*)", step)
    (tmp_path / "log").write_text("\n".join(
        json.dumps({"command": c, "output": o, "is_error": False}) for c, o in calls))
    (tmp_path / "report").write_text(json.dumps(report))
    assert verify(str(tmp_path / "report"), str(tmp_path / "log")) == 0


@pytest.mark.parametrize("report, step", EXAMPLES)
def test_example_with_unknown_correction_repeats_the_line(report, step):
    for finding in report["findings"]:
        if finding["confidence"] == "unverifiable":
            assert finding["should_say"] == finding["stale_line"]


def test_an_example_shows_an_mcp_only_finding():
    assert any("bm_" in step and "ssh " not in step and f["evidence"] is None
               for report, step in EXAMPLES for f in report["findings"])
