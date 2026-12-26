"""The package tests run the machine's own tools, whatever the packages under test bring into the SubOS."""
import os
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
BASH = shutil.which("bash")
pytestmark = [pytest.mark.static, pytest.mark.skipif(sys.platform == "win32" or not BASH, reason="the POSIX package tests")]


def run(script, home, path):
    done = subprocess.run([BASH, "-c", f'. "{ROOT}/.github/scripts/own-tools.sh"\n{script}'], capture_output=True, text=True,
                          env={"HOME": str(home), "PATH": path})
    assert done.returncode == 0, done.stderr
    return done.stdout


def test_a_package_that_brings_cut_does_not_answer_for_the_test(tmp_path):
    bin_dir = tmp_path / "subos/default/bin"
    bin_dir.mkdir(parents=True)
    shim = bin_dir / "cut"
    shim.write_text("#!/bin/sh\necho the package\n")
    shim.chmod(0o755)
    path = f"{bin_dir}{os.pathsep}/usr/bin{os.pathsep}/bin"
    ask = 'printf "a\\tb\\n" | cut -f1'
    assert run(ask, tmp_path, path) == "the package\n"
    # In the shell, in a substitution, and what the environment names is unchanged for the programs under test.
    assert run(f'own_tools "{tmp_path}" cut no-such-tool\n{ask}\nx=$({ask}); echo "$x"\nbash -c \'echo | cut\'', tmp_path, path) \
        == "a\na\nthe package\n"
