"""Negative results as evidence: run the auditor's probes, record them as the hook
does, and check them with the verifier."""
from __future__ import annotations

import json
import os
import re
import subprocess
from pathlib import Path

import pytest

from test_verify_evidence_grounded import BASE_REPORT, make_finding
from verify_evidence_grounded import verify

ROOT = Path(__file__).parent.parent
PROMPT = (ROOT / "agents" / "up-docs-audit-drift.md").read_text()
GREP_PROBE, SERVICE_PROBE = re.findall(r"^- `(ssh app-host '.*?')`", PROMPT, re.MULTILINE)
SSH_WORKS = 'shift; exec bash -c "$*"'


@pytest.fixture
def grounded(tmp_path):
    """Return a function: is the signature grounded after this command was run?"""
    def check(command: str, signature: str, *, ssh: str = SSH_WORKS, systemctl: str = "exit 1") -> bool:
        for name, body in {"ssh": ssh, "systemctl": systemctl}.items():
            (tmp_path / name).write_text(f"#!/bin/bash\n{body}\n")
            (tmp_path / name).chmod(0o755)
        env = {**os.environ, "PATH": f"{tmp_path}:{os.environ['PATH']}"}
        log = tmp_path / "log.jsonl"
        log.touch()
        proc = subprocess.run(["bash", "-c", command], capture_output=True, text=True, env=env)
        # Claude Code sends PostToolUse for exit 0, and for a grep without a hit. Any
        # other status goes to PostToolUseFailure, which the plugin does not hook.
        if proc.returncode == 0 or (command.startswith("grep ") and proc.returncode == 1):
            payload = {"tool_name": "Bash", "tool_input": {"command": command},
                       "tool_response": {"stdout": proc.stdout, "stderr": proc.stderr, "interrupted": False}}
            subprocess.run(["bash", str(ROOT / "scripts" / "capture-transcript.sh")], check=True,
                           input=json.dumps(payload), text=True, env={**env, "UP_DOCS_TRANSCRIPT_LOG": str(log)})
        report = tmp_path / "report.json"
        report.write_text(json.dumps({**BASE_REPORT, "findings": [make_finding(command, signature)]}))
        return verify(str(report), str(log)) == 0
    return check


@pytest.fixture
def grep_probe(tmp_path):
    conf = tmp_path / "app.conf"
    conf.write_text("NEW_KEY=1\n")
    return GREP_PROBE.replace("/etc/app.conf", str(conf)), conf


def test_absent_value_is_evidence(grounded, grep_probe):
    assert grounded(grep_probe[0], "OLD_KEY absent")


def test_present_value_does_not_prove_absence(grounded, grep_probe):
    grep_probe[1].write_text("OLD_KEY=1\n")
    assert not grounded(grep_probe[0], "OLD_KEY absent")


def test_missing_file_does_not_prove_absence(grounded, grep_probe):
    grep_probe[1].unlink()
    assert not grounded(grep_probe[0], "OLD_KEY absent")


def test_plain_grep_without_a_hit_is_no_evidence(grounded, grep_probe):
    assert not grounded(f"grep OLD_KEY {grep_probe[1]}", "OLD_KEY")


@pytest.mark.parametrize("state, status", [("active", 0), ("inactive", 3), ("inactive", 4)])
def test_service_state_is_evidence(grounded, state, status):
    assert grounded(SERVICE_PROBE, f"web: {state} ({status})", systemctl=f"echo {state}; exit {status}")


def test_failed_systemctl_is_no_evidence(grounded):
    assert not grounded(SERVICE_PROBE, "web:", systemctl="echo inactive; exit 1")


@pytest.mark.parametrize("probe, signature", [(GREP_PROBE, "OLD_KEY absent"), (SERVICE_PROBE, "web: inactive")])
def test_ssh_failure_is_no_evidence(grounded, probe, signature):
    assert not grounded(probe, signature, ssh="exit 255", systemctl="echo inactive; exit 3")
