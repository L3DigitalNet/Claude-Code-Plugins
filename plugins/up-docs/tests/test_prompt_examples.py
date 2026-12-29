"""The auditor learns its output from worked examples, so they must obey the rules
that validate_output.py and verify_evidence_grounded.py enforce on real reports."""
from __future__ import annotations

import json
import re
from pathlib import Path

import pytest

from validate_output import Finding

AUDITOR = Path(__file__).parent.parent / "agents" / "up-docs-audit-drift.md"


def worked_findings() -> list[tuple[dict, str]]:
    """Return (finding, audit step) for each example that records one finding."""
    result = []
    for example in re.findall(r"<example>.*?</example>", AUDITOR.read_text(), re.DOTALL):
        block = re.search(r"<finding_json>(.*?)</finding_json>", example, re.DOTALL)
        step = re.search(r"<audit_step>(.*?)</audit_step>", example, re.DOTALL)
        if not block or not step:
            continue
        payload = json.loads(re.sub(r"^\s*//.*$", "", block[1], flags=re.MULTILINE))
        if "findings" not in payload:  # the no-drift example shows a whole report
            result.append((payload, step[1]))
    return result


EXAMPLES = worked_findings()


def test_the_examples_were_found():
    """Without this, a changed tag name would leave the tests below with no cases."""
    assert len(EXAMPLES) >= 5


@pytest.mark.parametrize("finding, step", EXAMPLES, ids=lambda v: str(v["id"]) if isinstance(v, dict) else "")
def test_example_obeys_the_evidence_rule(finding, step):
    Finding.model_validate(finding)
    assert (finding["evidence"] is None) == (finding["confidence"] == "unverifiable")


@pytest.mark.parametrize("finding, step", EXAMPLES, ids=lambda v: str(v["id"]) if isinstance(v, dict) else "")
def test_example_cites_a_command_that_it_ran(finding, step):
    if finding["evidence"]:
        assert f"`{finding['evidence']['command']}`" in step


def test_an_example_shows_an_mcp_only_finding():
    assert any("bm_" in step and "ssh " not in step and f["evidence"] is None for f, step in EXAMPLES)
