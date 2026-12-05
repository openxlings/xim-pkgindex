"""uncover metadata, isolation, and offline-only command verification."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_no_exec_xvm, assert_no_typos, assert_required_fields,
    assert_uses_new_api, assert_valid_spec, assert_valid_type,
    assert_valid_xvm_node_kinds, assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/u/uncover.lua"
VERSION = "1.2.1"
REPO = Path(__file__).resolve().parents[2]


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
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert meta.programs == ["uncover"]

    @pytest.mark.static
    def test_resource_matrix(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter unavailable")
        subprocess.run([lua, "-", PKG_FILE, VERSION], input='''
import = function() end
dofile(arg[1])
local auto = package.extensions.autoupdate
assert(auto.source == package.repo .. "/releases")
assert(auto.resources.GLOBAL.required == true and auto.resources.CN == nil)
local counts = {linux = 2, macosx = 2, windows = 1}
for platform, expected in pairs(counts) do
    local section = package.xpm[platform]
    assert(section.latest.ref == arg[2] and section.deps == nil)
    local entry = section[arg[2]]
    local n = 0
    for arch, hash in pairs(entry.sha256) do
        assert(arch == "x86_64" or (platform ~= "windows" and arch == "aarch64"))
        assert(#hash == 64 and hash:match("^%x+$"))
        local url = section.source:gsub("%${version}", arg[2])
            :gsub("%${arch_alias}", assert(entry.arch_alias[arch]))
        local update = auto.resources.GLOBAL.url[platform][arch]
            :gsub("%${tag}", "v" .. arg[2]):gsub("%${version}", arg[2])
        assert(url == update)
        n = n + 1
    end
    assert(n == expected)
end
''', capture_output=True, text=True, check=True, cwd=REPO)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolated_hooks(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE))


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test("uncover"), "-y")
        suffix = ".exe" if os.name == "nt" else ""
        payloads = list((Path(xlings_home()) / "data" / "xpkgs").glob(
            "*-x-uncover/*/uncover" + suffix))
        assert payloads, "Install did not produce the uncover binary"
        assert any((p.parent / "LICENSE.md").is_file() and
                   (p.parent / "README.md").is_file() for p in payloads)


@pytest.fixture
def program():
    suffix = ".exe" if os.name == "nt" else ""
    for name in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        shim = Path(xlings_home()) / "subos" / name / "bin" / ("uncover" + suffix)
        if shim.is_file():
            return shim
    pytest.fail("uncover shim was not created")


def _run(program, tmp_path, *args):
    # Whitelist routing/OS variables: never pass inherited provider API keys.
    env = {key: os.environ[key] for key in (
        "PATH", "SystemRoot", "SYSTEMROOT", "COMSPEC", "PATHEXT",
        "XLINGS_HOME", "XLINGS_SUBOS",
    ) if key in os.environ}
    env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path),
               XDG_CONFIG_HOME=str(tmp_path / "config"),
               XDG_CACHE_HOME=str(tmp_path / "cache"),
               APPDATA=str(tmp_path / "appdata"),
               LOCALAPPDATA=str(tmp_path / "localappdata"),
               TMPDIR=str(tmp_path), TEMP=str(tmp_path), TMP=str(tmp_path))
    return subprocess.run([str(program), "-duc", *args], input="", cwd=tmp_path,
                          env=env, capture_output=True, text=True, timeout=20)


class TestVerify:
    @pytest.mark.verify
    def test_version_and_help(self, program, tmp_path):
        version = _run(program, tmp_path, "-version")
        assert version.returncode == 0, version.stdout + version.stderr
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in version.stdout + version.stderr
        help_result = _run(program, tmp_path, "-h")
        help_text = help_result.stdout + help_result.stderr
        assert help_result.returncode == 0, help_text
        assert "-disable-update-check" in help_text
        assert "-engine" in help_text and "shodan" in help_text and "censys" in help_text

    @pytest.mark.verify
    def test_empty_input_rejected_offline(self, program, tmp_path):
        # No queries, provider flags, or credentials: validation exits before
        # NewRunner constructs a service or sends any asset-search requests.
        result = _run(program, tmp_path)
        assert result.returncode != 0
        assert "no query provided" in result.stdout + result.stderr

    @pytest.mark.verify
    def test_registered(self):
        assert_xvm_registered("uncover")
