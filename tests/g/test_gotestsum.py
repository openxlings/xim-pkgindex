"""Official resource matrix and offline test2json/JUnit behavior for gotestsum."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET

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

PKG = "gotestsum"
PKG_FILE = "pkgs/g/gotestsum.lua"
VERSION = "1.13.0"
ROOT = Path(__file__).resolve().parents[2]


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _shim():
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    base = Path(xlings_home()) / "subos"
    bindir = base / subos / "bin"
    if subos == "current" and not bindir.is_dir():
        bindir = base / "default" / "bin"
    binary = bindir / ("gotestsum.exe" if os.name == "nt" else "gotestsum")
    assert binary.is_file(), f"Missing installed shim: {binary}"
    return binary


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_complete_official_matrix(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to validate V2 resources"
        script = r'''
import = function() end
dofile(arg[1])
assert(#package.archs == 2)
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/gotestyourself/gotestsum/releases")
assert(auto.resources.CN == nil and auto.resources.GLOBAL.required == true)
for platform, osname in pairs({linux="linux", macosx="darwin", windows="windows"}) do
    local target = package.xpm[platform]
    local version = target.latest.ref
    local entry = target[version]
    assert(version == "1.13.0" and target.deps == nil)
    for arch, alias in pairs({x86_64="amd64", aarch64="arm64"}) do
        assert(entry.arch_alias[arch] == alias)
        local hash = entry.sha256[arch]
        assert(#hash == 64 and hash:match("^%x+$"))
        local url = target.source:gsub("%${version}", version):gsub("%${arch_alias}", alias)
        local expected = "https://github.com/gotestyourself/gotestsum/releases/download/v"
            .. version .. "/gotestsum_" .. version .. "_" .. osname .. "_" .. alias .. ".tar.gz"
        assert(url == expected)
        local update = auto.resources.GLOBAL.url[platform][arch]
        assert(update:gsub("%${tag}", "v" .. version):gsub("%${version}", version) == url)
    end
end
'''
        result = subprocess.run([lua, "-", str(ROOT / PKG_FILE)], input=script,
                                capture_output=True, text=True, cwd=ROOT, timeout=10)
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_boundaries(self):
        for check in (assert_no_exec_xvm, assert_no_bashrc_modification,
                      assert_no_direct_path_modification, assert_no_direct_pkg_manager,
                      assert_uses_new_api):
            check(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\(|try\s*\{)", source)
        imports = set(re.findall(r'import\("([^"]+)"\)', source))
        assert imports <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell", "xim.pkgindex.winpath",
        }


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_payload(self):
        _xlings("install", under_test(PKG), "-y", "--agent")
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        namespace = under_test(PKG).split(":", 1)[0]
        payload = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / expected
        exe = "gotestsum.exe" if os.name == "nt" else "gotestsum"
        for filename in (exe, "LICENSE", "LICENSE.md", "README.md"):
            assert (payload / filename).is_file(), f"Missing payload: {payload / filename}"
        assert _shim().is_file()


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        result = subprocess.run([str(_shim()), "--version"], capture_output=True,
                                text=True, timeout=10)
        assert result.returncode == 0, result.stderr
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout

    @pytest.mark.verify
    @pytest.mark.parametrize("outcome", ["pass", "fail"])
    def test_raw_command_reports_without_go(self, tmp_path, outcome):
        # Exercise the real test2json consumer offline, without Go or modules.
        events = [
            {"Action": "start", "Package": "example/offline"},
            {"Action": "run", "Package": "example/offline", "Test": "TestOffline"},
            {"Action": outcome, "Package": "example/offline", "Test": "TestOffline", "Elapsed": 0.01},
            {"Action": outcome, "Package": "example/offline", "Elapsed": 0.01},
        ]
        data = "".join(json.dumps(event) + "\n" for event in events)
        producer = tmp_path / "test event producer.py"
        producer.write_text("import sys\nsys.stdout.write(" + repr(data) + ")\n"
                            + f"sys.exit({int(outcome == 'fail')})\n", encoding="utf-8")
        junit = tmp_path / "test report.xml"
        jsonfile = tmp_path / "test events.json"
        empty_path = tmp_path / "empty-path"
        empty_path.mkdir()
        env = {**os.environ, "PATH": str(empty_path), "GOVERSION": "offline-test"}
        result = subprocess.run(
            [str(_shim()), "--format", "testname", "--no-color", "--junitfile", str(junit),
             "--jsonfile", str(jsonfile), "--raw-command", "--", sys.executable, str(producer)],
            capture_output=True, text=True, encoding="utf-8", env=env, cwd=tmp_path, timeout=15,
        )
        output = result.stdout + result.stderr
        assert (result.returncode == 0) == (outcome == "pass"), output
        assert "DONE 1 tests" in output, output
        report = ET.parse(junit).getroot()
        cases = report.findall(".//testcase")
        assert len(cases) == 1 and cases[0].attrib["name"] == "TestOffline"
        assert (cases[0].find("failure") is not None) == (outcome == "fail")
        assert [json.loads(line) for line in jsonfile.read_text().splitlines()] == events
