"""tools/res/graphics/publish.sh: a publish is both regions, read back.

The script talks to gh, gitany and the two download hosts; here they are stubs
on PATH, and the CN download fails a given number of times first -- GitCode's
answer after a few uploads in a row. The script tries the CN half again with a
pause, and a package whose CN copy never reads back fails the run by name.
"""
import os
from pathlib import Path
import subprocess

import pytest

pytestmark = pytest.mark.static
ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "tools/res/graphics/publish.sh"

STUBS = {
    "gh": "#!/bin/sh\nexit 0\n",
    "gitany": "#!/bin/sh\necho \"$*\" >> \"$STUB_LOG\"\nexit 0\n",
    # curl ... -o <out> <url>: GLOBAL gives the local file's bytes; CN fails
    # until the counter reaches CN_FAILS.
    "curl": r"""#!/bin/sh
out=""; url=""
while [ $# -gt 0 ]; do
  case "$1" in
    -o) out="$2"; shift 2 ;;
    -*) case "$1" in --max-time|--retry) shift 2 ;; *) shift ;; esac ;;
    *) url="$1"; shift ;;
  esac
done
case "$url" in
  https://gitcode.com/*)
    n=$(cat "$CN_COUNT" 2>/dev/null || echo 0); n=$((n + 1)); echo "$n" > "$CN_COUNT"
    [ "$n" -le "$CN_FAILS" ] && exit 22 ;;
esac
cp "$PAYLOAD" "$out"
""",
}


def run(tmp_path, cn_fails, tries=3):
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    for name, text in STUBS.items():
        (bin_dir / name).write_text(text)
        (bin_dir / name).chmod(0o755)
    dist = tmp_path / "dist"
    dist.mkdir()
    payload = dist / "libdemo-1.0-linux-aarch64.tar.gz"
    payload.write_bytes(b"payload bytes")
    env = dict(os.environ, PATH=f"{bin_dir}:{os.environ['PATH']}", PAYLOAD=str(payload),
               CN_FAILS=str(cn_fails), CN_COUNT=str(tmp_path / "cn-count"),
               STUB_LOG=str(tmp_path / "gitany.log"),
               XLINGS_RES_CN_TRIES=str(tries), XLINGS_RES_CN_PAUSE="0",
               XLINGS_GFX_README_DIR=str(tmp_path / "no-readme"))
    return subprocess.run(["bash", str(SCRIPT), str(dist)], env=env, capture_output=True, text=True,
                          timeout=120)


def test_a_cn_copy_read_back_on_a_later_try_publishes(tmp_path):
    result = run(tmp_path, cn_fails=1)
    assert result.returncode == 0, result.stdout + result.stderr
    assert "CN=yes" in result.stdout
    uploads = [line for line in (tmp_path / "gitany.log").read_text().splitlines() if "asset upload" in line]
    assert len(uploads) == 2, uploads   # tried twice


def test_a_cn_copy_that_never_reads_back_fails_the_run_by_name(tmp_path):
    result = run(tmp_path, cn_fails=99, tries=2)
    assert result.returncode == 3, result.stdout + result.stderr
    assert "libdemo 1.0" in result.stderr
    assert "did not read back after 2 tries" in result.stderr
