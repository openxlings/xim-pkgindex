"""Tests for the tombi package (tombi-toml/tombi CLI)."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_command_output,
    assert_config_registers_package_name,
    assert_install_succeeds,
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
    assert_xim_add_succeeds,
    assert_xvm_registered,
    assert_xvm_shim_exists,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home

PKG = "tombi"
PKG_FILE = "pkgs/t/tombi.lua"
VERSION = "1.12.7"
REPO = Path(__file__).resolve().parents[2]


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua5.3") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", *args],
        input=script,
        text=True,
        capture_output=True,
        check=True,
        cwd=REPO,
    ).stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture(scope="module")
def code(meta):
    return "\n".join(
        line for line in meta.raw_content.splitlines()
        if not line.lstrip().startswith("--")
    )


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)
        assert meta.spec == "2"

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_valid_xvm_node_kinds(self, meta):
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_config_registers_package_name(self, meta):
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_no_forbidden_xmake_apis(self, code):
        for pat in (r"\bpath\.", r"\bos\.host\s*\(", r"\bis_host\s*\(", r"\btry\s*\{", r"\braise\s*\("):
            assert not re.search(pat, code), f"forbidden xmake API pattern matched: {pat}"

    @pytest.mark.static
    def test_platforms_arches_sha256_and_autoupdate(self, meta):
        assert {"linux", "macosx", "windows"} <= set(meta.platforms)
        assert meta.programs == ["tombi"]
        _run_lua(
            '''
import = function() end
dofile(arg[1])
local ver = arg[2]

assert(package.spec == "2")
assert(package.ci and package.ci.mirror == true)
assert(package.xvm_enable == true)
assert(package.programs and #package.programs == 1 and package.programs[1] == "tombi")

local auto = assert(package.extensions and package.extensions.autoupdate)
assert(auto.source == "https://github.com/tombi-toml/tombi/releases")
local global = assert(auto.resources and auto.resources.GLOBAL)
assert(global.required == true)

local expected = {
    linux = { "x86_64", "aarch64" },
    macosx = { "x86_64", "aarch64" },
    windows = { "x86_64", "aarch64" },
}
for plat, arches in pairs(expected) do
    local sec = assert(package.xpm[plat], "missing platform " .. plat)
    assert(sec.deps == nil, "unexpected deps on " .. plat)
    assert(sec.latest and sec.latest.ref == ver, "latest mismatch on " .. plat)
    assert(type(sec.source) == "string")
    assert(sec.source:find("${version}", 1, true) and sec.source:find("${arch}", 1, true))
    local entry = assert(sec[ver], "missing version " .. ver .. " on " .. plat)
    for _, arch in ipairs(arches) do
        local h = assert(entry.sha256 and entry.sha256[arch], "missing sha256 on " .. plat .. "/" .. arch)
        assert(type(h) == "string" and #h == 64 and h:match("^%x+$"), "invalid sha256 on " .. plat .. "/" .. arch)
        local resolved_xpm = sec.source:gsub("%${version}", ver):gsub("%${arch}", arch)
        local tmpl = assert(global.url[plat] and global.url[plat][arch])
        local resolved_auto = tmpl:gsub("%${tag}", "v" .. ver):gsub("%${version}", ver)
        assert(resolved_xpm == resolved_auto, "xpm and autoupdate URLs disagree on " .. plat .. "/" .. arch)
    end
end
''',
            PKG_FILE,
            VERSION,
        )

    @pytest.mark.static
    def test_hooks_in_lua_sandbox(self):
        _run_lua(
            '''
import = function() end
dofile(arg[1])

local unpack_calls, require_calls, adds, rms = {}, {}, {}, {}
local install_file = "/cache/tombi-cli-1.12.7-x86_64-unknown-linux-musl.tar.gz"
local install_dir = "/xpkgs/tombi/1.12.7"

pkginfo = {
    install_file = function() return install_file end,
    install_dir = function() return install_dir end,
}
payload = {
    unpack = function(opt) table.insert(unpack_calls, opt) end,
    require = function(files) table.insert(require_calls, files) end,
}
xvm = {
    add = function(name, opts) table.insert(adds, {name, opts}) end,
    remove = function(name) table.insert(rms, name) end,
}

-- POSIX tarball with wrapper directory
assert(install())
assert(#unpack_calls == 1 and unpack_calls[1].extracted == "tombi-cli-1.12.7-x86_64-unknown-linux-musl")
assert(#require_calls == 1 and #require_calls[1] == 1 and require_calls[1][1] == "tombi")
assert(config())
assert(#adds == 1 and adds[1][1] == "tombi" and adds[1][2].bindir == install_dir)
assert(uninstall())
assert(#rms == 1 and rms[1] == "tombi")

-- Windows flat zip
unpack_calls, require_calls = {}, {}
install_file = "C:\\\\cache\\\\tombi-cli-1.12.7-x86_64-pc-windows-msvc.zip"
install_dir = "C:/xpkgs/tombi/1.12.7"
assert(install())
assert(#unpack_calls == 1 and unpack_calls[1].extracted == nil)
assert(#require_calls == 1 and #require_calls[1] == 1 and require_calls[1][1] == "tombi.exe")
''',
            PKG_FILE,
        )


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_no_direct_pkg_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_lua_and_libxpkg_only(self):
        src = Path(PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
        }


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=90)


class TestVerify:
    def _tombi_bin(self):
        suffix = ".exe" if os.name == "nt" else ""
        for subos in (
            os.environ.get("XLINGS_TEST_SUBOS", "current"),
            "default",
        ):
            shim = Path(xlings_home()) / "subos" / subos / "bin" / ("tombi" + suffix)
            if shim.is_file():
                return str(shim)
        raise AssertionError("Missing installed tombi shim in XLINGS_HOME/subos/*/bin")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version(self):
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert_command_output("tombi --version", contains=expected)

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_registered(self, monkeypatch):
        if not os.environ.get("XLINGS_TEST_SUBOS"):
            monkeypatch.setenv("XLINGS_TEST_SUBOS", "current")
        assert_xvm_registered("tombi")
        assert_xvm_shim_exists("tombi")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_format_check_and_lint(self):
        tombi_bin = self._tombi_bin()
        with tempfile.TemporaryDirectory() as work:
            good = Path(work) / "good.toml"
            good.write_text('[package]\nname = "tombi"\nversion = "1.12.7"\n', encoding="utf-8")
            proc_good = subprocess.run(
                [tombi_bin, "format", "--check", "--offline", str(good)],
                capture_output=True,
                text=True,
                encoding="utf-8",
                timeout=30,
            )
            assert proc_good.returncode == 0, proc_good.stdout + proc_good.stderr

            bad = Path(work) / "bad.toml"
            bad.write_text('[package]\nname="tombi"\n', encoding="utf-8")
            proc_bad = subprocess.run(
                [tombi_bin, "format", "--check", "--offline", str(bad)],
                capture_output=True,
                text=True,
                encoding="utf-8",
                timeout=30,
            )
            assert proc_bad.returncode != 0, "expected tombi format --check to reject unformatted TOML"

            lint_proc = subprocess.run(
                [tombi_bin, "lint", "--offline", str(good)],
                capture_output=True,
                text=True,
                encoding="utf-8",
                timeout=30,
            )
            assert lint_proc.returncode == 0, lint_proc.stdout + lint_proc.stderr
