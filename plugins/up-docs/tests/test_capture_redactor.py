"""The transcript capture must not write a secret, and must keep what auditors cite."""

import json
import subprocess
import sys
from pathlib import Path

import pytest

REDACTOR = Path(__file__).resolve().parent.parent / "scripts" / "_capture-redactor.py"
SECRET = "Zq7-example Value"
WORD = "Zq7exampleValue99"


def capture(text: str, tmp_path: Path) -> dict[str, str]:
    """Send the text once as command and once as output through the real script."""
    log = tmp_path / "log.jsonl"
    payload = {
        "tool_name": "Bash",
        "tool_input": {"command": text},
        "tool_response": {"stdout": text, "stderr": "", "interrupted": False},
    }
    subprocess.run(
        [sys.executable, str(REDACTOR), str(log)], input=json.dumps(payload), text=True, check=True
    )
    return json.loads(log.read_text())


@pytest.mark.parametrize(
    "text",
    [
        f'{{"password": "{SECRET}", "user": "app"}}',
        f'{{"password":"{SECRET}"}}',
        json.dumps({"body": json.dumps({"client_secret": SECRET})}),
        f'{{"data": {{"api_key": "{WORD}"}}}}',
        f"{{'token': '{SECRET}'}}",
        f"password: {WORD}",
        f'DB_PASSWORD="{SECRET}"',
        f"export BAO_TOKEN={WORD}",
        f'passphrase = "with \\" quote {SECRET}"',
        f'"secret": "{SECRET}',
        f"postgres://app:{WORD}@192.0.2.10/db",
        f"redis://:{WORD}@192.0.2.10:6379",
        f"Authorization: Basic {WORD}==",
        f"Authorization: Bearer {WORD}{WORD}",
        f"value hvs.{WORD}",
        f"-----BEGIN OPENSSH PRIVATE KEY-----\n{WORD}\n{WORD}\n-----END OPENSSH PRIVATE KEY-----",
    ],
)
def test_secret_is_not_written(text: str, tmp_path: Path) -> None:
    entry = capture(text, tmp_path)
    for field in ("command", "output"):
        assert "[REDACTED]" in entry[field]
        for part in {*SECRET.split(), WORD}:
            assert part not in entry[field]


@pytest.mark.parametrize(
    "text",
    [
        "token_count: 5120",
        "secret_path: services/app/db",
        "API_ADDR=192.0.2.10:8443",
        "https://example.com:8443/path?user=a@b",
        "LISTEN 0 128 *:9443 *:*",
        "web: inactive (3)",
        "PasswordAuthentication no",
    ],
)
def test_evidence_stays_readable(text: str, tmp_path: Path) -> None:
    entry = capture(text, tmp_path)
    assert entry["command"] == text
    assert entry["output"] == text


def test_neighbour_of_a_secret_stays(tmp_path: Path) -> None:
    entry = capture(f'{{"password": "{SECRET}", "port": 9443}}', tmp_path)
    assert entry["output"] == '{"password": "[REDACTED]", "port": 9443}'
