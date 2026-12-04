#!/usr/bin/env python3
"""The rolling release is published with gh clobber, not a gitany mirror plan.

The rolling release carries hundreds of assets. gitany's asset listing stops
at 30 entries, so a rerun cannot find a version whose name falls outside that
window and tries a duplicate upload (422). gh addresses the release directly.
"""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tools/publish_xim_index.sh"


def test_rolling_artifact_uses_gh_clobber(tmp_path):
    version = "test"
    (tmp_path / f"xim-index-{version}.tar.gz").write_bytes(b"artifact\n")
    (tmp_path / f"xim-index-{version}.manifest.json").write_text("{}\n", encoding="utf-8")

    result = subprocess.run(
        ["bash", str(SCRIPT), "--version", version, "--dir", str(tmp_path),
         "--skip-gitcode", "--dry-run"],
        capture_output=True, text=True)
    assert result.returncode == 0, result.stderr

    artifact = tmp_path / f"xim-index-{version}.tar.gz"
    pointer = tmp_path / "xim-index-latest.json"
    assert f"gh release upload latest {artifact} -R xlings-res/xim-index --clobber" in result.stdout
    assert f"gh release upload latest {pointer} -R xlings-res/xim-index --clobber" in result.stdout
    # The archive may still use gitany; the rolling tag must not.
    assert '"tag": "latest"' not in result.stdout
