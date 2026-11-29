"""htmlq metadata, resource matrix, isolated hooks, and selector smoke tests."""
from pathlib import Path
import os
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_config_registers_package_name,
    assert_valid_xvm_node_kinds, assert_no_exec_xvm,
    assert_no_bashrc_modification, assert_no_direct_path_modification,
    assert_uses_new_api, assert_no_direct_pkg_manager,
    assert_xim_add_succeeds, assert_install_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/h/htmlq.lua"
ROOT = Path(__file__).resolve().parents[2]


def selected_subos():
    base = Path(xlings_home()) / "subos"
    return os.environ.get("XLINGS_TEST_SUBOS") or ("current" if (base / "current").is_dir() else "default")


def htmlq_binary():
    suffix = ".exe" if os.name == "nt" else ""
    return str(Path(xlings_home()) / "subos" / selected_subos() / "bin" / ("htmlq" + suffix))


def run_lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter not installed")
    result = subprocess.run(
        [lua, "-", PKG_FILE], input=script, text=True,
        capture_output=True, cwd=ROOT, timeout=15,
    )
    assert result.returncode == 0, result.stdout + result.stderr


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
    def test_verified_resource_matrix(self):
        run_lua(r'''
function import() end
assert(loadfile(arg[1]))()
assert(package.name == "htmlq")
assert(#package.archs == 1 and package.archs[1] == "x86_64")
assert(package.repo == "https://github.com/mgdm/htmlq")
local expected = {
    linux = {"linux.tar.gz", "4f63c8d9d835aa1f18f472da2eb5fc88295ede6aebcc7949fd428403707fc74a"},
    macosx = {"darwin.tar.gz", "2df22ac78faa315388855b1341974f84265f283ef409d2b40ce04f222513addf"},
    windows = {"windows.zip", "58b9bb55279da2a58acd1465e0448cc9556e280f8208f60a5f669b2bd4617005"},
}
local count = 0
for platform, data in pairs(expected) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "0.4.0")
    assert(p.source == "https://github.com/mgdm/htmlq/releases/download/v${version}/htmlq-x86_64-" .. data[1])
    local hashes = p["0.4.0"].sha256
    assert(hashes.x86_64 == data[2])
    assert(hashes.aarch64 == nil)
    count = count + 1
end
assert(count == 3)
assert(package.xpm.linux.deps.runtime[1] == "xim:glibc@>=2.29")
assert(package.xpm.linux.deps.runtime[2] == "xim:gcc-runtime@>=15.1.0")
assert(package.xpm.windows.deps.runtime[1] == "xim:vcruntime")
''')

    @pytest.mark.static
    @pytest.mark.parametrize("platform", ["linux", "darwin", "windows"])
    def test_install_and_registration_hooks(self, platform):
        run_lua('local platform = "' + platform + '"\n' + r'''
function import() end
local suffix = platform == "windows" and ".zip" or ".tar.gz"
local archive = "/downloads/htmlq-x86_64-" .. platform .. suffix
local files = {
    ["/downloads/htmlq"] = true,
    ["/crt/bin/vcruntime140.dll"] = true,
    ["/crt/bin/msvcp140.dll"] = true,
}
local removed, registered, sealed, tarred = false, false, false, false
pkginfo = {
    install_file = function() return archive end,
    install_dir = function() return "/payload" end,
    dep_install_dir = function(name) assert(name == "xim:vcruntime"); return "/crt" end,
}
fs = {
    mkdir_p = function() end,
    files = function(dir)
        assert(dir == "/crt/bin")
        return {"/crt/bin/vcruntime140.dll", "/crt/bin/msvcp140.dll"}
    end,
}
os.isfile = function(p) return files[p] == true end
os.tryrm = function(p)
    assert(p == "/payload")
    for name in pairs(files) do if name:find("/payload/", 1, true) == 1 then files[name] = nil end end
end
os.mv = function(src, dst) assert(files[src], src); files[src] = nil; files[dst] = true end
os.cp = function(src, dst)
    assert(files[src], "runtime provider file missing: " .. src)
    assert(dst == "/payload/bin/" .. src:match("([^/]+)$"))
    files[dst] = true
end
payload = {
    unpack = function() assert(platform == "windows"); files["/payload/htmlq.exe"] = true end,
    present = function(list)
        for _, f in ipairs(list) do if not files["/payload/" .. f] then return false end end
        return true
    end,
}
payload.require = function(list) assert(payload.present(list), "missing payload"); return true end
shell = {exec = function(args)
    if args[1] == "/usr/bin/tar" then
        assert(platform == "darwin")
        assert(args[2] == "-xzf" and args[3] == archive)
        assert(args[4] == "-C" and args[5] == "/payload/bin")
        files["/payload/bin/htmlq"] = true
        tarred = true
    else
        assert(args[1] == "chmod" and args[2] == "+x" and args[3] == "/payload/bin/htmlq")
    end
end}
selfcontain = {seal = function(dir, paths)
    assert(platform == "linux" and dir == "/payload" and paths[1] == "bin")
    sealed = true
    return true
end}
xvm = {
    add = function(name, opts) assert(name == "htmlq" and opts.bindir == "/payload/bin"); registered = true end,
    remove = function(name) assert(name == "htmlq"); removed = true end,
}
assert(loadfile(arg[1]))()
assert(not installed())
assert(install())
assert(installed())
if platform == "windows" then
    assert(files["/payload/bin/vcruntime140.dll"])
    assert(files["/payload/bin/msvcp140.dll"])
end
assert(sealed == (platform == "linux"))
assert(tarred == (platform == "darwin"))
if platform == "windows" then
    files["/payload/bin/msvcp140.dll"] = nil
else
    files["/payload/bin/htmlq"] = nil
end
assert(not installed(), "incomplete payload must not be accepted")
assert(config() and registered)
assert(uninstall() and removed)
''')


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("assertion", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_isolation(self, assertion):
        assertion(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_api_boundary(self):
        source = (ROOT / PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.selfcontain", "xim.pkgindex.shell",
        }
        assert not re.search(r'\b(?:path\.|os\.host\(|os\.arch\(|try\s*\{|raise\()', source)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("htmlq"))


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        result = subprocess.run([htmlq_binary(), "--version"], capture_output=True, text=True, timeout=10)
        assert result.returncode == 0, result.stderr
        assert "htmlq 0.4.0" in result.stdout

    @pytest.mark.verify
    def test_registration(self, monkeypatch):
        monkeypatch.setenv("XLINGS_TEST_SUBOS", selected_subos())
        assert_xvm_registered("htmlq")

    @pytest.mark.verify
    def test_extract_text(self):
        result = subprocess.run(
            [htmlq_binary(), "--text", "h1"],
            input="<html><h1>Hello htmlq</h1><p>Not selected</p></html>",
            capture_output=True, text=True, timeout=10,
        )
        assert result.returncode == 0, result.stderr
        assert result.stdout.strip() == "Hello htmlq"
