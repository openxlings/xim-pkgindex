"""SeqKit's isolated lifecycle and deterministic offline sequence operations."""
import csv
import io
import json
import os
from pathlib import Path
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "seqkit"
PKG_FILE = "pkgs/s/seqkit.lua"
ROOT = Path(__file__).resolve().parents[2]
EXE = "seqkit.exe" if os.name == "nt" else "seqkit"


def run_xlings(*args):
    binary = Path(xlings_home()) / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def shim_path():
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        directory = base / name / "bin"
        if directory.is_dir():
            return directory / EXE
    pytest.fail("Missing active subos bin directory")


def run_seqkit(*args):
    result = subprocess.run([str(shim_path()), *args], capture_output=True,
                            text=True, encoding="utf-8", timeout=30)
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


def assert_fasta_operations(tmp_path):
    source = tmp_path / "sample.fa"
    source.write_text(">alpha description\nACGTN\n>beta\nAACG\n", encoding="utf-8")
    rows = list(csv.DictReader(io.StringIO(run_seqkit("stats", "--tabular", str(source))), delimiter="\t"))
    assert len(rows) == 1, rows
    row = rows[0]
    assert {key: row[key] for key in ("format", "type", "num_seqs", "sum_len", "min_len", "avg_len", "max_len")} == {
        "format": "FASTA", "type": "DNA", "num_seqs": "2", "sum_len": "9",
        "min_len": "4", "avg_len": "4.5", "max_len": "5",
    }
    assert run_seqkit("seq", "--seq-type", "dna", "--reverse", "--complement",
                      "--line-width", "0", str(source)) == ">alpha description\nNACGT\n>beta\nCGTT\n"
    assert source.read_text(encoding="utf-8") == ">alpha description\nACGTN\n>beta\nAACG\n"


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_installed_rejects_missing_binary(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter unavailable on this runner")
        result = subprocess.run([lua, "-", PKG_FILE], cwd=ROOT, input=r'''
function import() end
assert(loadfile(arg[1]))()
pkginfo = { install_dir = function() return "/isolated/seqkit" end }
payload = assert(loadfile("libs/payload.lua"))()
local files = {}
os.isfile = function(p) return files[p] == true end
assert(not installed(), "an empty directory is not an installation")
for _, exe in ipairs({"seqkit", "seqkit.exe"}) do
    files["/isolated/seqkit/" .. exe] = true
    assert(installed())
    files["/isolated/seqkit/" .. exe] = nil
    assert(not installed(), "a missing executable requires repair")
end
''', text=True, capture_output=True, timeout=30)
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in run_xlings("search", under_test(PKG), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_reinstall_remove(self, tmp_path):
        target = under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", ""))
        run_xlings("install", target, "--yes", "--agent")
        assert shim_path().is_file()
        payloads = [p for p in (Path(xlings_home()) / "data" / "xpkgs").glob("*-x-seqkit/*")
                    if (p / EXE).is_file()]
        assert payloads, "Installation must produce the real executable, not only a shim"
        assert_fasta_operations(tmp_path)
        run_xlings("install", target, "--yes", "--agent")
        assert_fasta_operations(tmp_path)
        shim = shim_path()
        run_xlings("remove", target, "--yes", "--agent")
        assert not shim.exists() and not shim.is_symlink()
        assert all(not p.exists() for p in payloads)
        registry = json.loads((shim.parent.parent / ".xlings.json").read_text(encoding="utf-8"))
        assert not (registry.get("workspace") or {}).get(PKG)
        # CI also verifies the package after these tests, then removes it itself.
        run_xlings("install", target, "--yes", "--agent")
        assert_fasta_operations(tmp_path)


class TestVerify:
    @pytest.mark.verify
    def test_version_and_fasta(self, tmp_path):
        version = os.environ.get("XLINGS_TEST_VERSION", "2.14.0")
        assert f"seqkit v{version}" in run_seqkit("version")
        assert_fasta_operations(tmp_path)
