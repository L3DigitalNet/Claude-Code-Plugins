#!/usr/bin/env python3
"""Helper for capture-transcript.sh — redact a PostToolUse JSON payload from
stdin, write one JSONL entry to argv[1], or fail open on any error.

Not invoked directly. Sibling to capture-transcript.sh; lives next to it
because mixing inline Python heredoc with stdin-piped JSON in one bash
script causes the heredoc to override stdin (heredoc-vs-pipe precedence)
and silently drop the data.
"""
from __future__ import annotations
import json
import re
import sys

if len(sys.argv) != 2:
    sys.exit(0)

LOG_PATH = sys.argv[1]
REDACT = "[REDACTED]"

# Names whose value is a secret. No suffix is allowed, so that `token_count` or
# `secret_path`, which auditors cite as evidence, stay readable. A prefix is
# (`dbPassword`, `secretapikey`); `tiktoken` is the one common word it would hit.
KEY = r'(?:password|passwd|passphrase|secret|(?<!tik)token|api[_-]?key|access[_-]?key|private[_-]?key)'
# The name may be quoted itself, also with escaped quotes (JSON inside a JSON string).
ASSIGN = KEY + r'\\*["\']?[ \t]*[=:][ \t]*'

# Each pattern captures the text before the secret in group 1, so that only the
# secret is replaced and the context stays. Best effort: a secret under another
# name is not found. Quoted values come first, because they can hold spaces; a
# missing closing quote (cut output) redacts to the end of the line.
SECRET_PATTERNS = [
    re.compile(r'(-----BEGIN [A-Z ]*PRIVATE KEY-----)(.*?)(?=-----END|\Z)', re.DOTALL),
    re.compile(r'(' + ASSIGN + r'\\+")((?:(?!\\+").)+)', re.IGNORECASE),
    re.compile(r'(' + ASSIGN + r'")((?:\\.|[^"\\\n])+)', re.IGNORECASE),
    re.compile(r"(" + ASSIGN + r"')([^'\n]+)", re.IGNORECASE),
    re.compile(r'(' + ASSIGN + r')((?:[^\s\'"\\]|\\(?!["\'])){4,})', re.IGNORECASE),
    re.compile(r'((?<![A-Za-z0-9_])(?:Bearer|Basic)\s+)([A-Za-z0-9._~+/=\-]{16,})', re.IGNORECASE),
    # Command-line options: --password x, --client-secret 'x y', curl -u user:x
    re.compile(r'(--[a-z\-]{0,30}' + KEY + r'[ =]+)("[^"\n]*"|\'[^\'\n]*\'|[^\s"\'\-]\S*)', re.IGNORECASE),
    re.compile(r'(\s(?:-u|--user)[ =]?["\']?(?!\d+:\d)[^\s:"\']+:)([^\s"\']+)'),
    re.compile(r'([a-z][a-z0-9+.\-]{0,20}://[^/?#\s:@"\']*:)([^/?#@\s"\']+)(?=@)', re.IGNORECASE),
    re.compile(r'(?<![A-Za-z0-9])(hv[sbr]\.)([A-Za-z0-9_\-]{8,})'),
    re.compile(r'(?<![A-Za-z0-9])(gh[ps]_)([A-Za-z0-9]{36,})'),
    # GitHub fine-grained PATs: github_pat_<22 chars>_<59 chars>
    re.compile(r'(?<![A-Za-z0-9])(github_pat_)([A-Za-z0-9_]{30,})'),
    # Anthropic API keys: sk-ant-<version>-<base64url-secret>.
    re.compile(r'(?<![A-Za-z0-9])(sk-ant-[a-zA-Z0-9]+-)([A-Za-z0-9_\-]{20,})'),
    re.compile(r'(?<![A-Za-z0-9])(AKIA)([A-Z0-9]{16})'),
]


def redact(s):
    if not isinstance(s, str):
        return s
    for pat in SECRET_PATTERNS:
        s = pat.sub(lambda m: m.group(1) + REDACT, s)
    return s


try:
    data = json.loads(sys.stdin.read())
except Exception:
    sys.exit(0)  # fail open

# For Bash, PostToolUse sends an object with stdout, stderr and interrupted, and
# no exit status: a call that exits non-zero goes to PostToolUseFailure instead,
# which this plugin does not hook, so it is never recorded here. The hook
# reference also says that a failed call's tool_response is a string.
resp = data.get("tool_response", {})
if isinstance(resp, dict):
    output = "\n".join(s for s in (resp.get("stdout"), resp.get("stderr")) if s)
    is_error = bool(resp.get("interrupted", False))
else:
    output = str(resp)
    is_error = True

# Truncate with 4 KiB slack BEFORE redaction (keeps the regexes cheap on huge
# logs), then cut to the final 4 KiB AFTER redaction (in the entry below) —
# cutting at the final size first could split a secret at the boundary, leaving
# a prefix too short for the patterns' minimum lengths, i.e. unredacted.
output = output[:8192]

entry = {
    "session_id": data.get("session_id", ""),
    "tool_use_id": data.get("tool_use_id", ""),
    "tool_name": data.get("tool_name", ""),
    "command": redact(data.get("tool_input", {}).get("command", "")),
    "output": redact(output)[:4096],
    "is_error": is_error,
    "agent_id": data.get("agent_id", ""),
    "agent_type": data.get("agent_type", ""),
}

try:
    with open(LOG_PATH, "a") as f:
        f.write(json.dumps(entry) + "\n")
except Exception:
    sys.exit(0)
