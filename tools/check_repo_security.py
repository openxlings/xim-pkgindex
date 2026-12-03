#!/usr/bin/env python3
"""Audit the repository settings the release/supply-chain plan depends on.

These are GitHub repository settings, not files: a PR cannot turn them on. This
script is the runnable half of the post-merge checklist:

  * secret scanning + push protection
  * required SHA pinning for actions
  * a main-only branch policy on every secret-bearing environment

It is manual/scheduled (`.github/workflows/security-audit.yml`), never a PR
gate, because it needs the admin-capable release token to read the settings.
"""
from __future__ import annotations

import argparse
import json
import os
import sys
import urllib.error
import urllib.request

API = "https://api.github.com"
ENVIRONMENTS = ("xlings-res-publish", "mirror-provision", "gitee-mirror")


def audit(repo: dict, actions: dict, environments: dict[str, dict],
          branch_policies: dict[str, list[dict]]) -> list[dict]:
    """Pure checks; the API calls below only supply the three JSON documents."""
    security = repo.get("security_and_analysis") or {}
    secret = (security.get("secret_scanning") or {}).get("status")
    push = (security.get("secret_scanning_push_protection") or {}).get("status")
    sha = (actions or {}).get("sha_pinning_required")
    checks = [
        {"name": "secret_scanning", "ok": secret == "enabled",
         "detail": f"secret_scanning={secret or 'missing'}"},
        {"name": "secret_scanning_push_protection", "ok": push == "enabled",
         "detail": f"push_protection={push or 'missing'}"},
        {"name": "sha_pinning_required", "ok": sha is True,
         "detail": f"sha_pinning_required={sha}"},
    ]
    for name in ENVIRONMENTS:
        rules = (environments.get(name) or {}).get("protection_rules") or []
        policies = branch_policies.get(name) or []
        ok = (any(rule.get("type") == "branch_policy" for rule in rules)
              and any(policy.get("name") == "main" and policy.get("type") == "branch"
                      for policy in policies))
        checks.append({
            "name": f"environment_{name}_main_only",
            "ok": ok,
            "detail": f"branch_policies={[p.get('name') for p in policies]}",
        })
    return checks


def _get(path: str, token: str) -> dict:
    request = urllib.request.Request(
        API + path,
        headers={"Accept": "application/vnd.github+json", "Authorization": f"Bearer {token}",
                 "X-GitHub-Api-Version": "2022-11-28"},
    )
    with urllib.request.urlopen(request, timeout=30) as answer:
        return json.load(answer)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", default="openxlings/xim-pkgindex")
    parser.add_argument("--token-env", default="GH_TOKEN",
                        help="environment variable holding an admin-capable token")
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args(argv)
    token = os.environ.get(args.token_env, "")
    if not token:
        print(f"error: {args.token_env} is empty", file=sys.stderr)
        return 2
    try:
        repo = _get(f"/repos/{args.repo}", token)
        actions = _get(f"/repos/{args.repo}/actions/permissions", token)
        environments = {name: _get(f"/repos/{args.repo}/environments/{name}", token)
                        for name in ENVIRONMENTS}
        branch_policies = {
            name: _get(f"/repos/{args.repo}/environments/{name}/deployment-branch-policies",
                       token).get("branch_policies", [])
            for name in ENVIRONMENTS
        }
    except urllib.error.HTTPError as exc:
        print(f"error: GitHub API {exc.code} for {exc.url}", file=sys.stderr)
        return 2
    except (urllib.error.URLError, TimeoutError) as exc:
        print(f"error: cannot reach GitHub API: {exc}", file=sys.stderr)
        return 2
    checks = audit(repo, actions, environments, branch_policies)
    if args.json:
        print(json.dumps(checks, indent=2))
    else:
        for check in checks:
            print(f"{'ok' if check['ok'] else 'MISSING':8} {check['name']}: {check['detail']}")
    return 0 if all(check["ok"] for check in checks) else 1


if __name__ == "__main__":
    raise SystemExit(main())
