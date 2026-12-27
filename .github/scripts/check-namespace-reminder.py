#!/usr/bin/env python3
"""Remind that a new community or third-party package carries `namespace` (X1).

A recipe this change adds, with no `namespace`, whose `repo` owner is not in
.github/official-owners.txt, gets one warning. Nothing fails: whether the
official maintainers keep the package is for the reviewer
(docs/specs/distribution-policy.md).

    check-namespace-reminder.py [base-ref]      default: $REVISION_BASE_REF, else origin/main
"""
import os
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
OWNERS = ROOT / ".github" / "official-owners.txt"

NAMESPACE = re.compile(r"^\s*namespace\s*=\s*[\"']([^\"']+)[\"']", re.M)
REPO = re.compile(r"^\s*repo\s*=\s*[\"']https?://(?:www\.)?(?:github\.com|gitcode\.com|gitee\.com)/([^/\"']+)", re.M)


def official_owners(path=OWNERS):
    lines = (line.strip() for line in path.read_text(encoding="utf-8").splitlines())
    return {line.lower() for line in lines if line and not line.startswith("#")}


def reminder(recipe_text, owners):
    """The reminder for one new recipe, or None where nothing is to be said."""
    # The package table ends where the hooks begin; a `namespace` in a hook is not the package's.
    table = re.split(r"^(?:import\(|function )", recipe_text, maxsplit=1, flags=re.M)[0]
    if NAMESPACE.search(table):
        return None
    repo = REPO.search(table)
    owner = repo.group(1) if repo else None
    if owner and owner.lower() in owners:
        return None
    whose = f"upstream owner `{owner}`" if owner else "no `repo` owner"
    return (f"a new package without `namespace` ({whose}, not in .github/official-owners.txt). "
            "A community or third-party package names who produced its binaries; "
            "leave it out only when the official maintainers keep the package.")


def added_recipes(base):
    out = subprocess.run(["git", "diff", "--diff-filter=A", "--name-only", f"{base}...HEAD", "--", "pkgs"],
                         cwd=ROOT, capture_output=True, text=True, check=True).stdout
    return [line for line in out.splitlines() if line.endswith(".lua")]


def main(argv):
    base = (argv[1] if len(argv) > 1 else None) or os.environ.get("REVISION_BASE_REF") or "origin/main"
    owners = official_owners()
    said = 0
    for recipe in added_recipes(base):
        text = reminder((ROOT / recipe).read_text(encoding="utf-8"), owners)
        if text:
            print(f"::warning file={recipe}::{text}")
            said += 1
    print(f"namespace reminder: {said} new package(s) to look at against {base}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
