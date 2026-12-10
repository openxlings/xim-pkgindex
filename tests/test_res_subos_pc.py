"""The staged .pc rewrite: a SubOS copy must name the SubOS, in every shape.

freetype 2.13.2's freetype2.pc came out of the aarch64 build with all four of
prefix, exec_prefix, libdir and includedir absolute (`/usr`, `/usr/lib`,
`/usr/include`); its x86_64 build of the same version used `${prefix}`. Both
are upstream's. meson sets PKG_CONFIG_ALLOW_SYSTEM_LIBS=1, so a surviving
`libdir=/usr/lib` reaches the compiler as `-L/usr/lib` -- measured on
harfbuzz 14.4.0, whose build the input check refused for exactly that.
"""
from pathlib import Path
import shutil
import subprocess

import pytest

pytestmark = pytest.mark.static
ROOT = Path(__file__).resolve().parents[1]
SUBOS = "/w/xh/subos/default"

AARCH64_FREETYPE = """prefix=/usr
exec_prefix=/usr
libdir=/usr/lib
includedir=/usr/include

Name: FreeType 2
Version: 26.1.20
Libs: -L${libdir} -lfreetype
Libs.private: -L/usr/lib/private -lz
Cflags: -I${includedir}/freetype2
"""

X86_64_FREETYPE = """prefix=/usr
includedir=${prefix}/include
libdir=${prefix}/lib

Name: FreeType 2
Version: 26.1.20
Libs: -L${libdir} -lfreetype
Cflags: -I${includedir}/freetype2
"""


@pytest.fixture(scope="module")
def rewrite(tmp_path_factory):
    if not shutil.which("bash") or not shutil.which("sed"):
        pytest.skip("needs bash and sed")
    text = (ROOT / "tools/res/graphics/build-in-subos.sh").read_text()
    start = text.index("rewrite_staged_pc() {")
    function = text[start:text.index("\n}\n", start) + 3]
    script = tmp_path_factory.mktemp("subos-pc") / "rewrite.sh"
    script.write_text("set -euo pipefail\n" + function + '\nrewrite_staged_pc "$@"\n')
    return script


def run(rewrite, tmp_path, body):
    pc = tmp_path / "sample.pc"
    pc.write_text(body)
    result = subprocess.run(["bash", str(rewrite), str(pc), SUBOS], text=True, capture_output=True, timeout=10)
    assert result.returncode == 0, result.stderr
    return pc.read_text()


def test_an_absolute_pc_is_fully_redirected(rewrite, tmp_path):
    out = run(rewrite, tmp_path, AARCH64_FREETYPE)
    assert f"prefix={SUBOS}/usr" in out
    assert f"exec_prefix={SUBOS}/usr" in out
    assert f"libdir={SUBOS}/usr/lib" in out
    assert f"includedir={SUBOS}/usr/include" in out
    assert f"-L{SUBOS}/usr/lib/private" in out
    assert "libdir=/usr/lib" not in out
    assert "-L/usr" not in out


def test_a_prefixed_pc_resolves_through_the_rewritten_prefix(rewrite, tmp_path):
    out = run(rewrite, tmp_path, X86_64_FREETYPE)
    assert f"prefix={SUBOS}/usr" in out
    assert "includedir=${prefix}/include" in out
    assert "libdir=${prefix}/lib" in out


def test_the_rewrite_is_idempotent(rewrite, tmp_path):
    pc = tmp_path / "sample.pc"
    pc.write_text(AARCH64_FREETYPE)
    for _ in range(2):
        result = subprocess.run(["bash", str(rewrite), str(pc), SUBOS], text=True, capture_output=True, timeout=10)
        assert result.returncode == 0, result.stderr
    out = pc.read_text()
    assert sum(1 for line in out.splitlines() if line == f"prefix={SUBOS}/usr") == 1
    assert f"{SUBOS}/usr/usr" not in out
