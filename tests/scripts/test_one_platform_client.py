"""CI reaches the platforms through one client (gitany), and a publishing token
is in the environment of the steps that use it and of no other.

.agents/docs/2026-12-04-gitany-ci-ecosystem-design.md, sections 5.2 and 5.3.
"""

from __future__ import annotations

import re
from pathlib import Path

import pytest
import yaml

pytestmark = pytest.mark.static

ROOT = Path(__file__).resolve().parents[2]
WORKFLOWS = sorted((ROOT / ".github" / "workflows").glob("*.yml"))
GH = re.compile(r"(^|[^A-Za-z0-9_./-])gh (api|release|run|issue|workflow|pr|auth|repo)\b")
PUBLISHING = ("XLINGS_RES_TOKEN", "GITCODE_TOKEN", "GITCODE_MIRROR_TOKEN")
# gh stays where gitany cannot be installed without changing what is tested:
# these jobs test the xlings they install into the runner's home.
GH_ALLOWED = {"luban-agent-workspace.yml", "native-binary-hosts.yml"}
# The updater's state store and its CI dispatch: the updater job installs no
# xlings, and its compare-and-swap of state.json has its own tests. Moving them
# is the updater's own change (design 5.5), not this one's.
GH_ALLOWED_TOOLS = {".github/scripts/autoupdate-state.py", ".github/scripts/autoupdate-dispatch.py"}


def jobs(path: Path) -> dict:
    return (yaml.safe_load(path.read_text(encoding="utf-8")) or {}).get("jobs") or {}


def test_no_gh_call_outside_the_stated_exceptions():
    offenders = [p.name for p in WORKFLOWS if p.name not in GH_ALLOWED and GH.search(p.read_text(encoding="utf-8"))]
    for tool in sorted((ROOT / "tools").rglob("*.py")) + sorted((ROOT / "tools").rglob("*.sh")) \
            + sorted((ROOT / ".github" / "scripts").glob("*.py")):
        name = str(tool.relative_to(ROOT))
        if name not in GH_ALLOWED_TOOLS and re.search(r"""\[['"]gh['"],|subprocess\.\w+\(\s*\[?\s*['"]gh['"]""", tool.read_text(encoding="utf-8")):
            offenders.append(name)
    assert offenders == []


def test_a_publishing_secret_is_never_at_job_or_workflow_level():
    for path in WORKFLOWS:
        doc = yaml.safe_load(path.read_text(encoding="utf-8")) or {}
        for scope, env in [("workflow", doc.get("env") or {})] + [(name, job.get("env") or {}) for name, job in jobs(path).items()]:
            for key, value in env.items():
                if any(f"secrets.{s}" in str(value) for s in PUBLISHING):
                    # a boolean of the secret's presence is not the secret
                    assert re.fullmatch(r"\$\{\{\s*secrets\.\w+\s*!=\s*''\s*\}\}", str(value)), f"{path.name}: {scope} env {key}"


def test_a_job_that_names_a_publishing_secret_declares_an_environment():
    for path in WORKFLOWS:
        for name, job in jobs(path).items():
            text = yaml.safe_dump(job)
            if any(f"secrets.{s}" in text for s in PUBLISHING):
                assert job.get("environment"), f"{path.name}: job {name} reads a publishing secret without an environment"


def test_setup_gitany_takes_no_token_and_pins_the_version():
    action = yaml.safe_load((ROOT / ".github/actions/setup-gitany/action.yml").read_text(encoding="utf-8"))
    assert set(action.get("inputs") or {}) == {"version"}
    pin = action["inputs"]["version"]["default"]
    recipe = (ROOT / "pkgs/g/gitany.lua").read_text(encoding="utf-8")
    assert f'["{pin}"]' in recipe, "the pin is a version the recipe in this checkout carries"
    for path in WORKFLOWS:
        for name, job in jobs(path).items():
            for step in job.get("steps") or []:
                if "setup-gitany" in str(step.get("uses", "")):
                    assert not step.get("with"), f"{path.name}: {name} passes inputs to setup-gitany"


def test_the_redactor_knows_gitany_s_token_names():
    text = (ROOT / "tools/redact.py").read_text(encoding="utf-8")
    assert "GITANY_TOKEN_GITHUB" in text and "GITANY_TOKEN_GITCODE" in text
