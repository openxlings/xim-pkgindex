"""tools/res/build.sh's factory-path scan, against the strings payloads carry.

The scan reads every file of a payload for paths of the machine that built it.
Its needles must BEGIN a path: a header that cites `https://en.cppreference.com/w/c/`
is not a leak, while `-I/w/xh/usr/include` is one. Measured: glib's installed
headers carry those URLs, and the unanchored needle refused the payload.
"""
from pathlib import Path
import shutil
import subprocess

import pytest

pytestmark = pytest.mark.static
ROOT = Path(__file__).resolve().parents[1]


@pytest.fixture(scope="module")
def checker(tmp_path_factory):
    if not shutil.which("bash"):
        pytest.skip("needs bash")
    text = (ROOT / "tools/res/build.sh").read_text()
    start = text.index("check_factory_paths() {")
    function = text[start:text.index("\n}\n", start) + 3]
    script = tmp_path_factory.mktemp("factory-paths") / "check.sh"
    script.write_text(
        "die() { printf '%s\\n' \"$*\" >&2; exit 1; }\n"
        + function + '\ncheck_factory_paths "$@"\n'
    )
    return script


def scan(checker, tmp_path, body):
    payload = tmp_path / "payload"
    payload.mkdir()
    (payload / "file.txt").write_text(body)
    return subprocess.run(["bash", str(checker), str(payload)], text=True, capture_output=True, timeout=10)


@pytest.mark.parametrize("body", [
    " * https://en.cppreference.com/w/c/compiler_support/23\n",
    " * https://en.cppreference.com/w/c/atomic/memory_order#Constants\n",
    "see https://example.com/tmp/tmp.xyz/data\n",
    "a normal runtime path: /home/alice/documents/x\n",
])
def test_a_url_containing_a_needle_is_not_a_build_path(checker, tmp_path, body):
    assert scan(checker, tmp_path, body).returncode == 0


@pytest.mark.parametrize("body", [
    "CFLAGS: -I/w/xh/subos/default/usr/include\n",
    "-L/w/gfx/src/build/lib\n",
    "RPATH=/w/gfx/dist/lib\n",
    "a path: /home/runner/work/pkg/main.c\n",
    "cache: /home/alice/.xlings_data/xpkgs\n",
    "scratch: /tmp/tmp.9aX/source.c\n",
])
def test_a_factory_path_is_refused(checker, tmp_path, body):
    assert scan(checker, tmp_path, body).returncode != 0
