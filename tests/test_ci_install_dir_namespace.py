"""The install job finds a payload under any namespace (docs/specs/distribution-policy.md, X1).

A namespace is the upstream's owner, which carries digits and hyphens (`rui314`,
`gale-labs`). The job's post-install check looked for `[a-z]+-x-<name>` and
reported a package that had installed as missing (#2214, mold).
"""
import re
import shutil
import subprocess
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
NAMESPACES = ("xim", "rui314", "gale-labs", "farnaherry", "a.b_c")


@pytest.mark.static
def test_posix_finds_every_namespace(tmp_path):
    bash = shutil.which("bash")
    if not bash or "\\" in str(tmp_path):
        pytest.skip("needs a POSIX bash")
    script = (ROOT / ".github/scripts/posix-test.sh").read_text(encoding="utf-8")
    function = re.search(r"^pkg_install_dirs\(\) \{\n.*?^\}\n", script, re.M | re.S).group(0)
    for namespace in NAMESPACES:
        (tmp_path / f"{namespace}-x-mold").mkdir()
    (tmp_path / "xim-x-moldova").mkdir()
    (tmp_path / "mold").mkdir()
    out = subprocess.run([bash, "-c", function + 'XPKGS_DIR="$1"; pkg_install_dirs mold', "-", str(tmp_path)],
                         capture_output=True, text=True, check=True).stdout
    assert sorted(Path(line).name for line in out.splitlines()) == sorted(f"{n}-x-mold" for n in NAMESPACES)


@pytest.mark.static
def test_windows_uses_the_same_namespace_characters():
    posix = (ROOT / ".github/scripts/posix-test.sh").read_text(encoding="utf-8")
    windows = (ROOT / ".github/scripts/windows-test.ps1").read_text(encoding="utf-8")
    assert "^[A-Za-z0-9_.-]+-x-${pkg}$" in posix
    assert "^[A-Za-z0-9_.-]+-x-$([regex]::Escape($pkgName))$" in windows
