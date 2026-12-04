"""Official ctop raw binaries; daemon-free version and CLI help verification."""
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys

import pytest

from tests.lib.assertions import (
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
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "ctop"
PKG_FILE = "pkgs/c/ctop.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "0.7.7"
HASHES = {
    "linux/x86_64": "b78374734ebe3d14b6edee3d5512c911c250d7fa7f3f964cb00acd3bc5a02a09",
    "linux/aarch64": "d8d91e0fea53a8c78fa81192f078272e5a92f0ea6c4f0e38ec7c944d76e6f02f",
    "macosx/x86_64": "1f83852ec37fbe3ba12364c64fd070ac3b7ea233c61e81cd076d54f0a2c932bf",
    "windows/x86_64": "77a980cbd716e63fc6b3ca9ec8c78d5e602c3d02e88d4a7613033dd4caeda5a7",
}
SUPPORTED = pytest.mark.skipif(
    (sys.platform, platform.machine().lower()) not in {
        ("linux", "x86_64"), ("linux", "aarch64"), ("linux", "arm64"),
        ("darwin", "x86_64"), ("win32", "amd64"), ("win32", "x86_64"),
    },
    reason="No indexed upstream binary for this platform/architecture",
)


def _lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter not available")
    result = subprocess.run(
        [lua, "-", str(ROOT / PKG_FILE), *args], input=script,
        capture_output=True, text=True, timeout=15, cwd=ROOT,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    names = [os.environ["XLINGS_TEST_SUBOS"]] if os.environ.get("XLINGS_TEST_SUBOS") else ["current", "default"]
    for name in names:
        candidate = Path(xlings_home()) / "subos" / name / "bin" / (PKG + suffix)
        if candidate.is_file():
            return candidate
    pytest.fail("Installed ctop shim is missing")


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2" and meta.name == PKG
        assert meta.programs == [PKG]

    @pytest.mark.static
    def test_verified_matrix_and_update_templates(self):
        output = _lua(r'''
function import() end
dofile(arg[1])
assert(table.concat(package.archs, ",") == "x86_64,aarch64")
assert(package.licenses[1] == "MIT" and package.xvm_enable)
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/bcicen/ctop/releases")
assert(auto.resources.GLOBAL.required and not auto.resources.CN)
local expected = {
    linux = { x86_64 = "linux-amd64", aarch64 = "linux-arm64" },
    macosx = { x86_64 = "darwin-amd64" },
    windows = { x86_64 = "windows-amd64" },
}
for plat, arches in pairs(expected) do
    local p = assert(package.xpm[plat])
    assert(p.latest.ref == "0.7.7" and not p.deps)
    local v = p["0.7.7"]
    -- Missing macOS/Windows ARM64 hashes must fail closed, not select amd64.
    for arch in pairs(v.sha256) do assert(arches[arch], "unexpected architecture") end
    for arch in pairs(v.arch_alias) do assert(arches[arch], "unexpected architecture alias") end
    for arch, asset in pairs(arches) do
        local url = "https://github.com/bcicen/ctop/releases/download/v0.7.7/ctop-0.7.7-" .. asset
        local resolved = p.source:gsub("%${version}", "0.7.7"):gsub("%${arch_alias}", assert(v.arch_alias[arch]))
        assert(resolved == url)
        local updated = auto.resources.GLOBAL.url[plat][arch]:gsub("%${tag}", "v0.7.7"):gsub("%${version}", "0.7.7")
        assert(updated == url)
        print(plat .. "/" .. arch .. " " .. assert(v.sha256[arch]))
    end
end
''')
        assert dict(line.split() for line in output.splitlines()) == HASHES

    @pytest.mark.static
    @pytest.mark.parametrize("target", ["linux-amd64", "linux-arm64", "darwin-amd64", "windows-amd64"])
    def test_raw_binary_hooks_and_missing_payload(self, target):
        _lua(r'''
function import() end
dofile(arg[1])
-- Load the actual shared assertion helper, not a permissive import stub.
payload = dofile("libs/payload.lua")
local target = arg[2]
local windows = target == "windows-amd64"
local binary = windows and "ctop.exe" or "ctop"
local archive = (windows and "C:\\cache\\" or "/cache/") .. "ctop-0.7.7-" .. target
local dir = "/isolated/ctop"
local present, moved, chmod, added, removed = false, false, false, false, false
pkginfo = {
    name = function() return "ctop" end,
    install_file = function() return archive end,
    install_dir = function() return dir end,
}
fs = { mkdir_p = function(p) assert(p == dir) end }
os.isfile = function(p) return p == archive or (p == dir .. "/" .. binary and present) end
os.mv = function(src, dst)
    assert(src == archive and dst == dir .. "/" .. binary)
    moved, present = true, true
end
system = { exec = function(cmd)
    assert(not windows and cmd == 'chmod +x "/isolated/ctop/ctop"')
    chmod = true
end }
xvm = {
    add = function(name, opts) assert(name == "ctop" and opts.bindir == dir); added = true end,
    remove = function(name) assert(name == "ctop"); removed = true end,
}
assert(not installed())
assert(install() and installed() and moved and chmod == not windows)
assert(config() and added)
assert(uninstall() and removed)
present = false
os.mv = function() end
local ok, err = pcall(install)
assert(not ok and tostring(err):find("files missing", 1, true))
os.isfile = function() return false end
ok, err = pcall(install)
assert(not ok and tostring(err):find("missing downloaded binary", 1, true))
''', target)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_host_mutations_or_daemon(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', source)
        assert not re.search(r'\b(?:systemctl|dockerd|sudo)\b', source)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @SUPPORTED
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


class TestVerify:
    @pytest.mark.verify
    @SUPPORTED
    def test_version_without_docker(self):
        result = subprocess.run(
            [str(_shim()), "-v"], capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert result.stdout.startswith("ctop version " + VERSION + ", build ")

    @pytest.mark.verify
    @SUPPORTED
    def test_cli_help_without_docker(self):
        # The interactive container UI requires a terminal and container engine;
        # help exposes supported connectors/filter/sort options without either.
        result = subprocess.run(
            [str(_shim()), "-h"], capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        output = result.stdout + result.stderr
        for fragment in ("interactive container viewer", "usage: ctop", "-connector", "filter containers", "select container sort field", "available connectors:"):
            assert fragment in output

    @pytest.mark.verify
    @SUPPORTED
    def test_invalid_option_is_rejected_without_docker(self):
        result = subprocess.run(
            [str(_shim()), "-not-a-ctop-option"], capture_output=True, text=True, timeout=15,
        )
        assert result.returncode != 0
        assert "flag provided but not defined" in result.stdout + result.stderr
