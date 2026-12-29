"""Self-tests for verify_evidence_grounded.py."""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

SCRIPT = Path(__file__).parent / "verify_evidence_grounded.py"


def run_verify(tmp_path, report: dict, transcript_lines: list[dict]) -> tuple[int, str]:
    rp = tmp_path / "report.json"
    tp = tmp_path / "transcript.jsonl"
    rp.write_text(json.dumps(report))
    tp.write_text("\n".join(json.dumps(rec) for rec in transcript_lines) + "\n")
    proc = subprocess.run(
        [sys.executable, str(SCRIPT), str(rp), str(tp)],
        capture_output=True,
        text=True,
    )
    return proc.returncode, proc.stdout


BASE_REPORT = {
    "findings": [],
    "escalation": {"triggered": False, "reasons": []},
    "stats": {
        "total_findings": 0,
        "by_layer": {"repo": 0, "wiki": 0, "notion": 0},
        "high_confidence": 0,
        "unverifiable": 0,
        "destructive_fixes_required": 0,
    },
}


def make_finding(command: str, signature: str, *, confidence: str = "high",
                 use_id: str | None = None) -> dict:
    ev = {"command": command, "expected_output_signature": signature}
    if use_id:
        ev["source_tool_use_id"] = use_id
    return {
        "id": 1,
        "layer": "wiki",
        "page": "Test",
        "page_id": "x",
        "stale_line": "old",
        "should_say": "new",
        "confidence": confidence,
        "destructive_fix": False,
        "evidence": ev,
    }


def test_empty_report_passes(tmp_path):
    rc, out = run_verify(tmp_path, BASE_REPORT, [])
    assert rc == 0
    assert "grounded" in out


def test_grounded_evidence_passes(tmp_path):
    """Both command and expected_output_signature appear in matching record."""
    report = {**BASE_REPORT, "findings": [make_finding(
        "ssh app-host 'grep API_ADDR /etc/foo'",
        "192.0.2.10",
    )]}
    transcript = [{
        "tool_name": "Bash",
        "tool_use_id": "tu1",
        "command": "ssh app-host 'grep API_ADDR /etc/foo'",
        "output": "API_ADDR=192.0.2.10\n",
        "is_error": False,
    }]
    rc, _ = run_verify(tmp_path, report, transcript)
    assert rc == 0


def test_command_ran_but_output_contradicts_fails(tmp_path):
    """CR-003 specific: command appears in transcript but output contradicts the
    expected signature. v1 verifier would have falsely passed this."""
    report = {**BASE_REPORT, "findings": [make_finding(
        "ssh llm-host 'cat /opt/agentd/version.txt'",
        "1.0.0",  # auditor claims this output
    )]}
    transcript = [{
        "tool_name": "Bash",
        "tool_use_id": "tu1",
        "command": "ssh llm-host 'cat /opt/agentd/version.txt'",
        "output": "0.8.0\n",  # actual output is different
        "is_error": False,
    }]
    rc, out = run_verify(tmp_path, report, transcript)
    assert rc == 1
    parsed = json.loads(out)
    assert parsed["not_grounded"][0]["finding_id"] == 1


def test_command_never_ran_fails(tmp_path):
    """Bug #4 original scenario: cat version.txt was never invoked."""
    report = {**BASE_REPORT, "findings": [make_finding(
        "ssh llm-host 'cat /opt/agentd/version.txt'",
        "1.0.0",
    )]}
    transcript = [{
        "tool_name": "Bash",
        "tool_use_id": "tu99",
        "command": "pct list",
        "output": "VMID NAME\n100 agentd",
        "is_error": False,
    }]
    rc, out = run_verify(tmp_path, report, transcript)
    assert rc == 1
    parsed = json.loads(out)
    assert parsed["not_grounded"][0]["finding_id"] == 1


def verify_one(tmp_path, evidence_command: str, **record) -> int:
    """Verify one finding with signature "v1" against one transcript record."""
    report = {**BASE_REPORT, "findings": [make_finding(evidence_command, "v1")]}
    rec = {"tool_name": "Bash", "tool_use_id": "tu1", "command": "ssh app-host 'cat /etc/version'",
           "output": "v1\n", "is_error": False, **record}
    return run_verify(tmp_path, report, [rec])[0]


def test_identical_command_is_the_control_case(tmp_path):
    """The negative cases below differ from this one in a single respect."""
    assert verify_one(tmp_path, "ssh app-host 'cat /etc/version'") == 0


def test_fragment_of_the_command_fails(tmp_path):
    assert verify_one(tmp_path, "ssh app-host") == 1


def test_command_with_an_addition_fails(tmp_path):
    assert verify_one(tmp_path, "ssh app-host 'cat /etc/version' | head -1") == 1


def test_empty_evidence_command_fails(tmp_path):
    assert verify_one(tmp_path, "", command="") == 1


def test_empty_record_command_fails(tmp_path):
    """An empty string is a substring of every command."""
    assert verify_one(tmp_path, "ssh app-host 'cat /etc/version'", command="") == 1


def test_failed_call_fails(tmp_path):
    assert verify_one(tmp_path, "ssh app-host 'cat /etc/version'", is_error=True) == 1


def test_record_without_a_status_fails(tmp_path):
    assert verify_one(tmp_path, "ssh app-host 'cat /etc/version'", is_error=None) == 1


def test_source_tool_use_id_narrows_search(tmp_path):
    """When source_tool_use_id is set, search is scoped to that single record."""
    report = {**BASE_REPORT, "findings": [make_finding(
        "echo hi",
        "hi",
        use_id="tu_target",
    )]}
    transcript = [
        {"tool_name": "Bash", "tool_use_id": "tu_other",
         "command": "echo hi", "output": "hi\n", "is_error": False},
        # The matching tool_use_id record exists but its command is different
        {"tool_name": "Bash", "tool_use_id": "tu_target",
         "command": "ls /tmp", "output": "junk", "is_error": False},
    ]
    rc, _ = run_verify(tmp_path, report, transcript)
    # tu_target's command doesn't contain 'echo hi', so it is not grounded
    assert rc == 1


def test_source_tool_use_id_grounded(tmp_path):
    """The tool_use_id-pinned record must itself match command + signature."""
    report = {**BASE_REPORT, "findings": [make_finding(
        "echo hi",
        "hi",
        use_id="tu_target",
    )]}
    transcript = [
        {"tool_name": "Bash", "tool_use_id": "tu_target",
         "command": "echo hi", "output": "hi\n", "is_error": False},
    ]
    rc, _ = run_verify(tmp_path, report, transcript)
    assert rc == 0


def test_unverifiable_finding_skipped_with_null_evidence(tmp_path):
    """Unverifiable findings represent failed commands; null evidence is fine."""
    finding = make_finding("does-not-matter", "does-not-matter", confidence="unverifiable")
    finding["evidence"] = None
    report = {**BASE_REPORT, "findings": [finding]}
    rc, _ = run_verify(tmp_path, report, [])
    assert rc == 0


def test_high_confidence_with_null_evidence_fails(tmp_path):
    finding = make_finding("x", "y")
    finding["evidence"] = None
    report = {**BASE_REPORT, "findings": [finding]}
    rc, out = run_verify(tmp_path, report, [])
    assert rc == 1
    parsed = json.loads(out)
    assert "evidence is null" in parsed["not_grounded"][0]["reason"]


def test_malformed_transcript_lines_skipped(tmp_path):
    rp = tmp_path / "report.json"
    tp = tmp_path / "transcript.jsonl"
    report = {**BASE_REPORT, "findings": [make_finding(
        "ssh app-host 'echo hi'",
        "hi",
    )]}
    rp.write_text(json.dumps(report))
    tp.write_text(
        "not-valid-json\n"
        + json.dumps({"tool_name": "Bash", "tool_use_id": "tu1",
                      "command": "ssh app-host 'echo hi'", "output": "hi\n",
                      "is_error": False}) + "\n"
    )
    proc = subprocess.run(
        [sys.executable, str(SCRIPT), str(rp), str(tp)],
        capture_output=True, text=True,
    )
    assert proc.returncode == 0


def test_unverifiable_finding_with_evidence_fails(tmp_path):
    """Otherwise an invented command could travel in a finding that nothing checks."""
    report = {**BASE_REPORT, "findings": [make_finding("x", "y", confidence="unverifiable")]}
    rc, out = run_verify(tmp_path, report, [])
    assert rc == 1
    assert "not null" in json.loads(out)["not_grounded"][0]["reason"]
