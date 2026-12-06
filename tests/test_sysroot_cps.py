"""libs/sysroot.lua: a CPS description a payload carries reaches a subos.

relocate_cps writes the payload's absolute `prefix` into each
`<src_rel>/<name>/<name>.cps`, because a reader that finds the file through the
subos view (`usr/lib/cps/<name>/`) would otherwise take the view for the prefix;
declare_cps declares each package directory into `usr/lib/cps/`, which makes
the subos's `usr/` a CPS prefix. Both are what `mcpp emit xpkg --package` writes
into a library package's entry, beside relocate_pkgconfig and declare_pkgconfig.
"""
import json
import shutil
import subprocess
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parent.parent
LIB = REPO / "libs" / "sysroot.lua"
HARNESS = REPO / "tests" / "lua" / "sysroot_cps_harness.lua"

pytestmark = pytest.mark.static


def lua():
    exe = shutil.which("lua5.4") or shutil.which("lua")
    if not exe:
        pytest.fail("Lua 5.4 is required for the sysroot tests")
    return exe


def run(*args):
    return subprocess.run([lua(), str(HARNESS), str(LIB), *args],
                          capture_output=True, text=True, check=True).stdout.strip()


def payload(tmp_path, text):
    root = tmp_path / "xpkgs" / "acme.imaging" / "1.2.0"
    cps = root / "lib" / "x86_64-linux-gnu" / "cps" / "acme.imaging"
    cps.mkdir(parents=True)
    (cps / "acme.imaging.cps").write_text(text)
    return root, cps / "acme.imaging.cps"


DESCRIPTION = """{
  "cps_version": "0.15.0",
  "name": "acme.imaging",
  "cps_path": "@prefix@/lib/x86_64-linux-gnu/cps/acme.imaging",
  "components": { "imaging": { "type": "archive",
                               "location": "@prefix@/lib/x86_64-linux-gnu/libimaging.a" } }
}
"""


def test_relocate_writes_the_payloads_prefix(tmp_path):
    root, cps = payload(tmp_path, DESCRIPTION)
    assert run("relocate", str(root), "lib/x86_64-linux-gnu/cps") == "OK"
    data = json.loads(cps.read_text())
    assert data["prefix"] == str(root)
    assert data["cps_path"] == "@prefix@/lib/x86_64-linux-gnu/cps/acme.imaging"
    # Idempotent: a second run replaces the member rather than adding one.
    assert run("relocate", str(root), "lib/x86_64-linux-gnu/cps") == "OK"
    text = cps.read_text()
    assert text.count('"prefix"') == 1 and json.loads(text)["prefix"] == str(root)


def test_relocate_without_descriptions_is_a_no_op(tmp_path):
    assert run("relocate", str(tmp_path), "lib/x86_64-linux-gnu/cps") == "OK"


def test_declare_places_each_package_under_usr_lib_cps(tmp_path):
    root, _ = payload(tmp_path, DESCRIPTION)
    out = run("declare", str(root), "lib/x86_64-linux-gnu/cps")
    assert out == "lib/x86_64-linux-gnu/cps/acme.imaging -> usr/lib/cps/acme.imaging"
