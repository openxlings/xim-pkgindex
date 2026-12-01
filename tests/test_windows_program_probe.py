"""Exercise the Windows smoke probe with real, bounded child processes."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

import pytest

ROOT = Path(__file__).resolve().parents[1]
HARNESS = ROOT / ".github/scripts/windows-test.ps1"
pytestmark = pytest.mark.static


@pytest.fixture
def probe(tmp_path):
    pwsh = shutil.which("pwsh")
    if not pwsh:
        pytest.skip("PowerShell 7 is needed to execute the Windows probe")
    runner = tmp_path / "probe.ps1"
    runner.write_text(r'''
$ErrorActionPreference = "Stop"
$tokens = $null
$errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($env:PROBE_HARNESS, [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw ($errors | Out-String) }
$fn = $ast.Find({ param($node)
    $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq "Invoke-ProgramProbe"
}, $true)
Invoke-Expression $fn.Extent.Text
$argsList = @($env:PROBE_ARGS | ConvertFrom-Json)
Invoke-ProgramProbe -FilePath $env:PROBE_EXE -ProbeArgs $argsList -TimeoutMs ([int]$env:PROBE_TIMEOUT) | ConvertTo-Json -Compress
''', encoding="utf-8")

    def run(code=None, *, timeout=2000, executable=sys.executable):
        args = ["-c", code] if code is not None else []
        env = dict(os.environ, PROBE_HARNESS=str(HARNESS), PROBE_EXE=executable,
                   PROBE_ARGS=json.dumps(args), PROBE_TIMEOUT=str(timeout))
        result = subprocess.run([pwsh, "-NoProfile", "-File", str(runner)], env=env,
                                text=True, capture_output=True, timeout=10)
        assert result.returncode == 0, result.stdout + result.stderr
        return json.loads(result.stdout)

    return run


def test_probe_is_noninteractive_and_drains_both_output_streams(probe):
    result = probe("import sys; assert not sys.stdin.isatty(); assert not sys.stdout.isatty(); "
                   "assert not sys.stderr.isatty(); assert sys.stdin.read() == ''; "
                   "print('version 1.2.3'); print('diagnostic', file=sys.stderr)")
    assert result["Status"] == "exited"
    assert result["ExitCode"] == 0
    assert "version 1.2.3" in result["Output"]
    assert "diagnostic" in result["Output"]


def test_probe_accepts_usage_errors_not_launch_failures(probe, tmp_path):
    result = probe("import sys; print('usage'); sys.exit(2)")
    assert result["Status"] == "exited" and result["ExitCode"] == 2
    result = probe(executable=str(tmp_path / "missing-program.exe"))
    assert result["Status"] == "not-executable"


def test_probe_drains_more_than_a_pipe_buffer(probe):
    result = probe("import sys; sys.stdout.write('x' * 100000); sys.stderr.write('y' * 100000)")
    assert result["Status"] == "exited"
    assert result["Output"].count("x") == 100000
    assert result["Output"].count("y") == 100000


def test_timeout_stops_the_shim_child_before_retry_or_uninstall(probe, tmp_path):
    marker = tmp_path / "orphan-ran"
    child = f"import time; from pathlib import Path; time.sleep(1.5); Path({str(marker)!r}).touch()"
    result = probe(f"import subprocess, sys, time; subprocess.Popen([sys.executable, '-c', {child!r}]); time.sleep(60)",
                   timeout=500)
    assert result["Status"] == "timeout"
    # A surviving child would write after its shim has been killed.
    time.sleep(1.6)
    assert not marker.exists()


@pytest.mark.skipif(os.name != "nt", reason="Windows loader exit codes are native-only")
@pytest.mark.parametrize("status", [0xC000007B, 0xC0000135, 0xC0000139, 0xC0000142])
def test_probe_rejects_windows_loader_failures(probe, status):
    result = probe(f"import ctypes; ctypes.windll.kernel32.ExitProcess({status})")
    assert result["Status"] == "not-executable"


def test_harness_prefers_version_and_still_fails_both_bad_probes():
    source = HARNESS.read_text()
    smoke = source.split("# --- run what the package advertises", 1)[1].split("# --- uninstall ---", 1)[0]
    assert smoke.index('ProbeArgs @("--version")') < smoke.index('ProbeArgs @("/?")')
    assert 'if ($result.Status -eq "timeout")' in smoke
    assert '(program-not-executable:$prog)' in smoke
    assert '(program-hangs:$prog)' in smoke
    assert 'if ($result.Status -eq "exited")' in smoke
