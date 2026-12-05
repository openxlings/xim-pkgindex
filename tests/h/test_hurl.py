"""Hurl's verified upstream archives, isolated routing, and runtime completeness."""
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import current_platform, under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/h/hurl.lua"


def run_lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    subprocess.run(
        [lua, "-", PKG_FILE], input="import = function() end\ndofile(arg[1])\n" + script,
        text=True, capture_output=True, check=True,
    )


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_verified_resources_and_update_matrix(self):
        run_lua('''
assert(package.spec == "2")
assert(package.name == "hurl" and package.xvm_enable)
assert(package.licenses[1] == "Apache-2.0")
assert(#package.programs == 2 and package.programs[1] == "hurl" and package.programs[2] == "hurlfmt")
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(not package.xpm.linux and not package.xpm.ubuntu and not package.xpm.debian)
assert(not package.xpm.windows["8.1.0"].aarch64)
assert(package.xpm.windows.deps.runtime[1] == "xim:vcruntime")
local expected = {
    macosx = {
        x86_64 = {"x86_64-apple-darwin.tar.gz", "54b1101ab2a8912b9ec5730981ed59900dc4d9de3cdd8bdd2d457df5258b961e"},
        aarch64 = {"aarch64-apple-darwin.tar.gz", "f5c6bf73172779e9d22b87249727d1c0ac232137f07df0c7d73b3ec4bcaa9f3b"},
    },
    windows = {
        x86_64 = {"x86_64-pc-windows-msvc.zip", "dd4eb70d966f37f872d5df9be3926ea18d97e9a93f216cd0875bf0db447d7798"},
    },
}
local au = package.extensions.autoupdate
assert(au.source == "https://github.com/Orange-OpenSource/hurl/releases")
assert(au.resources.GLOBAL.required == true and not au.resources.CN)
assert(not au.resources.GLOBAL.url.linux)
for platform, arches in pairs(expected) do
    local p = package.xpm[platform]
    assert(p.latest.ref == "8.1.0")
    for arch, resource in pairs(arches) do
        local entry = p["8.1.0"][arch]
        local url = "https://github.com/Orange-OpenSource/hurl/releases/download/8.1.0/hurl-8.1.0-" .. resource[1]
        assert(entry.url == url and entry.sha256 == resource[2])
        local template = au.resources.GLOBAL.url[platform][arch]
        assert(template:gsub("${tag}", "8.1.0"):gsub("${version}", "8.1.0") == url)
    end
end
''')

    @pytest.mark.static
    @pytest.mark.parametrize("arch", ["x86_64", "aarch64"])
    def test_macos_archive_layout_and_both_programs(self, arch):
        run_lua('''
local archive = "/cache/hurl-8.1.0-ARCH-apple-darwin.tar.gz"
local files, unpacked = {}, nil
pkginfo = {
    install_file = function() return archive end,
    install_dir = function() return "/pkg" end,
}
payload = {
    unpack = function(opts)
        unpacked = opts
        files["bin/hurl"], files["bin/hurlfmt"] = true, true
    end,
    present = function(required)
        for _, rel in ipairs(required) do if not files[rel] then return false end end
        return true
    end,
    require = function(required)
        assert(payload.present(required), "missing program")
        return true
    end,
}
assert(not installed())
assert(install())
assert(unpacked.extracted == "hurl-8.1.0-ARCH-apple-darwin" and unpacked.strip == 1)
assert(installed())
files["bin/hurlfmt"] = nil
assert(not installed(), "installed must check hurlfmt, not just hurl")
files["bin/hurlfmt"], files["bin/hurl"] = true, nil
assert(not installed(), "installed must check hurl")
archive = ""
assert(not pcall(install), "empty install_file must fail")
'''.replace("ARCH", arch))

    @pytest.mark.static
    def test_windows_preserves_dlls_and_copies_runtime(self):
        run_lua(r'''
local files, copies, unpacked = {}, {}, nil
local upstream = {"hurl.exe", "hurlfmt.exe", "iconv-2.dll", "libcurl.dll", "libxml2.dll", "nghttp2.dll", "z.dll"}
pkginfo = {
    install_file = function() return "C:\\cache\\hurl-8.1.0-x86_64-pc-windows-msvc.zip" end,
    install_dir = function() return "/pkg" end,
    dep_install_dir = function(name) assert(name == "xim:vcruntime"); return "/crt" end,
}
local runtime = {"/crt/bin/vcruntime140.dll", "/crt/bin/msvcp140.dll"}
fs = { files = function(dir) assert(dir == "/crt/bin"); return runtime end }
os.isfile = function(p) return p:match("^/crt/bin/") ~= nil end
os.cp = function(src, dst) copies[#copies + 1] = {src, dst}; files[dst:sub(6)] = true end
payload = {
    unpack = function(opts)
        unpacked = opts
        for _, rel in ipairs(upstream) do files[rel] = true end
    end,
    present = function(required)
        for _, rel in ipairs(required) do if not files[rel] then return false end end
        return true
    end,
    require = function(required) assert(payload.present(required), "missing payload"); return true end,
}
assert(not installed())
assert(install())
assert(unpacked.extracted == nil and unpacked.strip == nil, "upstream ZIP is flat")
assert(#copies == 2 and copies[1][2] == "/pkg/vcruntime140.dll" and copies[2][2] == "/pkg/msvcp140.dll")
assert(installed())
local all = {table.unpack(upstream)}
all[#all + 1], all[#all + 2] = "vcruntime140.dll", "msvcp140.dll"
for _, rel in ipairs(all) do
    files[rel] = nil
    assert(not installed(), "missing file must invalidate payload: " .. rel)
    files[rel] = true
end
runtime = {}
assert(not pcall(install), "empty runtime inventory must fail")
runtime = {"/crt/bin/vcruntime140.dll"}
os.isfile = function() return false end
assert(not pcall(install), "missing runtime provider file must fail")
pkginfo.dep_install_dir = nil
assert(not pcall(install), "missing dependency lookup must fail closed")
''')

    @pytest.mark.static
    @pytest.mark.parametrize("windows", [False, True])
    def test_xvm_routes_and_uninstall(self, windows):
        archive = "hurl.zip" if windows else "hurl.tar.gz"
        bindir = "/pkg" if windows else "/pkg/bin"
        run_lua('''
local added, removed = {}, {}
pkginfo = {
    install_file = function() return "ARCHIVE" end,
    install_dir = function() return "/pkg" end,
}
xvm = {
    add = function(name, opts) added[#added + 1] = name; assert(opts.bindir == "BINDIR") end,
    remove = function(name) removed[#removed + 1] = name end,
}
assert(config() and #added == 2 and added[1] == "hurl" and added[2] == "hurlfmt")
assert(uninstall() and #removed == 2 and removed[1] == "hurl" and removed[2] == "hurlfmt")
'''.replace("ARCHIVE", archive).replace("BINDIR", bindir))

    @pytest.mark.static
    def test_verification_executes_native_programs(self, monkeypatch):
        commands, registered = [], []

        def run_native(args, **kwargs):
            assert args in (["hurl", "--version"], ["hurlfmt", "--version"])
            assert not kwargs.get("shell", False)
            commands.append(args)
            return subprocess.CompletedProcess(args, 0, f"{args[0]} 8.1.0\n", "")

        monkeypatch.setattr(subprocess, "run", run_native)
        monkeypatch.setitem(globals(), "assert_xvm_registered", registered.append)
        TestVerify().test_programs()
        assert commands == [["hurl", "--version"], ["hurlfmt", "--version"]]
        assert registered == ["hurl", "hurlfmt"]


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        src = Path(PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', src)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\(|os\.exec\()", src)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @pytest.mark.skipif(current_platform() not in ("macosx", "windows"), reason="No Linux runtime provider")
    def test_install(self):
        assert_install_succeeds(under_test("hurl"))


class TestVerify:
    @pytest.mark.verify
    @pytest.mark.skipif(current_platform() not in ("macosx", "windows"), reason="No Linux runtime provider")
    def test_programs(self):
        for program in ("hurl", "hurlfmt"):
            # Launch the native shim directly: Windows bash may be WSL's launcher.
            result = subprocess.run(
                [program, "--version"], capture_output=True, text=True, timeout=15,
            )
            output = result.stdout + result.stderr
            assert result.returncode == 0, f"{program} failed (exit={result.returncode}): {output}"
            assert f"{program} 8.1.0" in output
            assert_xvm_registered(program)
