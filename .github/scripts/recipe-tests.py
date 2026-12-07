#!/usr/bin/env python3
"""Run the lifecycle and verify tests of the recipes a change edits.

A recipe's test module states what its installed payload must be: the files a
consumer reads, the manifest of a base package, the output of its programs
(docs/20-testing.md, levels L3 and L4). The install job installs and removes
the planned recipes; this step installs each recipe the change edits again,
on the host of the job, runs the module's lifecycle tests, installs it again
and runs its verify tests, so the statement is checked of a payload that is
there. (A removal takes the payload and its registration with
it: xlings 2026.12.5.1 found a verify test reading what an older client's
removal had left behind.)

    recipe-tests.py pkgs/a/aarch64-linux-gnu-sysroot.lua ...

A recipe without a module, or whose module has no test of these levels for
this host, is named in the summary and is not a failure: the levels below
(static, isolation) and the install itself have run for it. A recipe of
`namespace = "config"` is skipped by the same rule as the install step's (its
install writes the user's configuration), and so is one that states
`ci = { install = false, why = ... }`. A failing test fails the job.

The name is the one the install step registered: the namespace the recipe
declares, else `xim:` or `local:` (tests.lib.platform_utils.under_test). A
name the home does not know makes the client refresh its index, which takes
the install step's overlays with it.
"""
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
NO_TESTS = 5   # pytest: nothing was collected or everything was deselected
LEVELS = ["-m", "lifecycle or verify"]

sys.path.insert(0, str(ROOT))
from tests.lib.platform_utils import under_test  # noqa: E402
from tests.lib.xpkg_parser import parse_xpkg  # noqa: E402


def module_of(recipe):
    path = pathlib.PurePosixPath(recipe)
    return ROOT / "tests" / path.parent.name / ("test_" + path.stem.replace("-", "_") + ".py")


def name_of(recipe, namespace=""):
    """The name that installs the recipe under test (tests.lib.platform_utils)."""
    path = pathlib.PurePosixPath(recipe)
    if path.parent.name == "luban":
        return f"luban:{path.stem}"
    if namespace not in ("", "local", "xim"):
        return f"{namespace}:{path.stem}"
    return under_test(path.stem)


def main(recipes):
    without, failed = [], []
    for recipe in recipes:
        meta = parse_xpkg(str(ROOT / recipe))
        namespace = meta.namespace
        if namespace == "config":
            without.append(f"{recipe}: namespace 'config', not installed in CI (as in the install step)")
            continue
        if not meta.ci_install:
            without.append(f"{recipe}: ci.install = false ({meta.ci_why}), not installed in CI")
            continue
        module = module_of(recipe)
        if not module.is_file():
            without.append(f"{recipe}: no test module ({module.relative_to(ROOT)})")
            continue
        collected = subprocess.call([sys.executable, "-m", "pytest", str(module), *LEVELS,
                                     "--collect-only", "-q"], cwd=ROOT, stdout=subprocess.DEVNULL)
        if collected == NO_TESTS:
            without.append(f"{recipe}: no lifecycle or verify test")
            continue
        print(f"::group::{recipe}", flush=True)
        name = name_of(recipe, namespace)
        codes = []
        # Lifecycle first (a module's own install and uninstall), then verify,
        # each after an install: a lifecycle test that ends with the removal
        # (sixteen modules do) leaves verify nothing to read otherwise.
        for level in ("lifecycle", "verify"):
            print(f"$ xlings install {name} -y", flush=True)
            installed = subprocess.call(["xlings", "install", name, "-y"], cwd=ROOT)
            if installed != 0:
                print(f"::warning::{recipe}: `xlings install {name}` exited {installed}; its tests say what is missing")
            codes.append(subprocess.call([sys.executable, "-m", "pytest", str(module), "-m", level,
                                          "--tb=short", "-q", "-x", "-rs"], cwd=ROOT))
        print("::endgroup::", flush=True)
        if all(code == NO_TESTS for code in codes):
            without.append(f"{recipe}: no lifecycle or verify test")
        elif any(code not in (0, NO_TESTS) for code in codes):
            failed.append(recipe)
    for line in without:
        print(line)
    for recipe in failed:
        print(f"::error::{recipe}: its lifecycle or verify tests failed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
