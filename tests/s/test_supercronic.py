"""Supercronic: raw Linux payloads and non-executing crontab validation."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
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
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "supercronic"
PKG_FILE = "pkgs/s/supercronic.lua"
ROOT = Path(__file__).resolve().parents[2]


def run_lua(source):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required to evaluate the recipe"
    subprocess.run(
        [lua, "-", PKG_FILE, "libs/payload.lua"],
        input=source,
        text=True,
        capture_output=True,
        check=True,
        cwd=ROOT,
        timeout=15,
    )


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_linux_resource_matrix(self):
        run_lua(r'''
function import() end
assert(loadfile(arg[1]))()
assert(package.spec == "2")
assert(package.name == "supercronic")
assert(#package.programs == 1 and package.programs[1] == "supercronic")
assert(#package.archs == 2)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
for platform in pairs(package.xpm) do assert(platform == "linux") end
local linux = package.xpm.linux
assert(linux.latest.ref == "0.2.51")
local release = linux[linux.latest.ref]
local aliases = {x86_64 = "amd64", aarch64 = "arm64"}
local count = 0
for arch, hash in pairs(release.sha256) do
    assert(aliases[arch] and release.arch_alias[arch] == aliases[arch])
    assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
    local url = linux.source:gsub("%${version}", linux.latest.ref)
                            :gsub("%${arch_alias}", release.arch_alias[arch])
    assert(url == "https://github.com/aptible/supercronic/releases/download/v0.2.51/supercronic-linux-" .. aliases[arch])
    count = count + 1
end
assert(count == 2)
''')

    @pytest.mark.static
    def test_hooks_assert_payload_and_route_only_command(self):
        run_lua(r'''
local files, calls, execs = {}, {}, {}
local dir = "/store/supercronic/0.2.51"
local source = "/cache/supercronic-linux-amd64"
pkginfo = {
    install_dir = function() return dir end,
    install_file = function() return source end,
    name = function() return "supercronic" end,
}
xvm = {
    add = function(name, opts) calls[#calls + 1] = {"add", name, opts} end,
    remove = function(name) calls[#calls + 1] = {"remove", name} end,
}
system = {exec = function(cmd) execs[#execs + 1] = cmd end}
function import(name)
    if name == "xim.pkgindex.payload" then payload = dofile(arg[2]) end
end
os.isfile = function(p) return files[p] == true end
os.tryrm = function(p) files[p .. "/supercronic"] = nil end
os.mkdir = function() end
os.mv = function(src, dst)
    assert(files[src])
    files[src], files[dst] = nil, true
end
assert(loadfile(arg[1]))()
assert(not installed())
files[source] = true
assert(install())
assert(files[dir .. "/supercronic"] and installed())
assert(#execs == 1 and execs[1] == 'chmod +x "' .. dir .. '/supercronic"')
assert(config() and uninstall())
assert(#calls == 2)
assert(calls[1][1] == "add" and calls[1][2] == "supercronic")
assert(calls[1][3].bindir == dir)
assert(calls[2][1] == "remove" and calls[2][2] == "supercronic")
files[dir .. "/supercronic"] = nil
assert(not installed())
-- A failed landing must fail closed, using the real shared payload helper.
os.mv = function() end
local ok, err = pcall(install)
assert(not ok and tostring(err):find("supercronic", 1, true))
''')


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.libxpkg.system", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', source)
        assert "crontab " not in source
        assert "systemctl" not in source
        assert "service " not in source


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG))


@pytest.fixture
def supercronic_bin():
    subos = Path(xlings_home()) / "subos"
    selected = os.environ.get("XLINGS_TEST_SUBOS")
    candidates = [subos / selected / "bin" / PKG] if selected else [
        subos / name / "bin" / PKG for name in ("current", "default")
    ]
    binary = next((path for path in candidates if path.is_file()), None)
    assert binary, "Supercronic shim must exist in the isolated xlings home"
    return str(binary)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version(self, supercronic_bin):
        result = subprocess.run(
            [supercronic_bin, "-version"], capture_output=True, text=True,
            check=True, timeout=15,
        )
        assert os.environ.get("XLINGS_TEST_VERSION", "0.2.51") in result.stdout

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_valid_crontab_without_running_jobs(self, supercronic_bin, tmp_path):
        marker = tmp_path / "must-not-exist"
        crontab = tmp_path / "crontab"
        crontab.write_text(f"* * * * * touch '{marker}'\n", encoding="utf-8")
        result = subprocess.run(
            [supercronic_bin, "-test", str(crontab)],
            capture_output=True, text=True, check=True, timeout=15,
        )
        assert "crontab is valid" in result.stdout + result.stderr
        assert not marker.exists(), "-test must never execute the cron job"

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_invalid_crontab_is_rejected(self, supercronic_bin, tmp_path):
        crontab = tmp_path / "invalid-crontab"
        crontab.write_text("not a cron schedule\n", encoding="utf-8")
        result = subprocess.run(
            [supercronic_bin, "-test", str(crontab)],
            capture_output=True, text=True, timeout=15,
        )
        assert result.returncode != 0
