#!/usr/bin/env python3
"""Remove credentials from text that may reach a log, an issue or an artifact.

Two layers, because one is never enough:

1. The literal values of known secret environment variables are replaced. This
   catches a rotated credential whose shape we did not predict.
2. Format patterns catch query parameters, userinfo URLs, and the common token
   prefixes even when the value is not in this process's environment.

`redact()` also collapses whitespace and bounds the result, so a multi-line
subprocess dump cannot smuggle a token past a one-line caller.
"""

from __future__ import annotations

import os
import re
from urllib.parse import urlsplit, urlunsplit

# Long-lived credentials that may appear in a child process's output. GITHUB_TOKEN
# is short-lived but is still a bearer credential while it lives.
KNOWN_SECRET_ENV = (
    "GITCODE_TOKEN",
    "GITCODE_MIRROR_TOKEN",
    "GH_TOKEN",
    "GITHUB_TOKEN",
    "XLINGS_RES_TOKEN",
    "GITEE_TOKEN",
    "GITEE_SSH_KEY",
    # gitany's accounts, set on the steps that call it
    "GITANY_TOKEN_GITHUB",
    "GITANY_TOKEN_GITCODE",
)

PATTERNS = (
    # ?access_token=..., private_token=..., token=...
    re.compile(r"(?i)\b(?:access_token|private_token|token)\b\s*[=:]\s*[^\s&\"']+"),
    # Authorization: Bearer ..., PRIVATE-TOKEN: ...
    re.compile(r"(?i)\b(?:authorization|private-token)\b\s*[:=]\s*(?:bearer\s+)?[^\s&\"']+"),
    # https://user:password@host/... (also matches oauth2:<token>@)
    re.compile(r"https://[^/\s:@]+:[^@\s]+@"),
    re.compile(r"\bgh[pousr]_[A-Za-z0-9]{20,}\b"),
    re.compile(r"\bgithub_pat_[A-Za-z0-9_]{20,}\b"),
    re.compile(r"\bglpat-[A-Za-z0-9_-]{20,}\b"),
    # Bare credential forms GitCode/GitHub use in command lines or remotes.
    re.compile(r"\b(?:x-access-token|oauth2):[^@\s]+"),
)


def known_secrets() -> tuple[str, ...]:
    values = []
    for name in KNOWN_SECRET_ENV:
        value = os.environ.get(name)
        if value and len(value) >= 8 and value not in values:
            values.append(value)
    return tuple(values)


def safe_url(url: str) -> str:
    """A URL with no userinfo, query or fragment: safe to put in a log line."""
    parts = urlsplit(str(url))
    host = parts.hostname or ""
    if parts.port:
        host = f"{host}:{parts.port}"
    return urlunsplit((parts.scheme, host, parts.path, "", ""))


def redact(text: object, limit: int = 300) -> str:
    """One bounded line with known secrets and recognizable credentials removed."""
    value = " ".join(str(text).split())
    for secret in known_secrets():
        # A private key carries newlines; the text has already been collapsed.
        value = value.replace(" ".join(secret.split()), "<redacted>")
    for pattern in PATTERNS:
        value = pattern.sub("<redacted>", value)
    if len(value) <= limit:
        return value
    return value[: limit - 3] + "..."
