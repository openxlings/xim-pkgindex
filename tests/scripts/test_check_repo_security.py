"""The D7c settings audit names each gap instead of a bare failure."""

from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

import check_repo_security  # noqa: E402


def _repo(secret="enabled", push="enabled"):
    return {"security_and_analysis": {
        "secret_scanning": {"status": secret},
        "secret_scanning_push_protection": {"status": push},
    }}


def _environments():
    return {name: {"protection_rules": [{"type": "branch_policy"}]}
            for name in check_repo_security.ENVIRONMENTS}


def _policies(name="main"):
    return {env: [{"name": name, "type": "branch"}]
            for env in check_repo_security.ENVIRONMENTS}


def test_all_settings_on():
    checks = check_repo_security.audit(
        _repo(), {"sha_pinning_required": True}, _environments(), _policies())
    assert all(check["ok"] for check in checks)


def test_each_gap_is_reported():
    checks = check_repo_security.audit(
        _repo("disabled", "disabled"), {"sha_pinning_required": False},
        {name: {"protection_rules": []} for name in check_repo_security.ENVIRONMENTS},
        {name: [] for name in check_repo_security.ENVIRONMENTS})
    assert {check["name"] for check in checks if not check["ok"]} == {
        "secret_scanning", "secret_scanning_push_protection",
        "sha_pinning_required",
        "environment_xlings-res-publish_main_only",
        "environment_mirror-provision_main_only",
        "environment_gitee-mirror_main_only",
    }


def test_wrong_branch_does_not_count():
    checks = check_repo_security.audit(
        _repo(), {"sha_pinning_required": True}, _environments(), _policies("release"))
    assert all(not check["ok"] for check in checks
               if check["name"].startswith("environment_"))
