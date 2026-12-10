"""D2 recipe contracts and browser-free SVG rendering."""
from pathlib import Path
import re
import shutil
import subprocess
import xml.etree.ElementTree as ET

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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/d/d2.lua"
REPO = Path(__file__).resolve().parents[2]


def _latest_ref():
    """The version `latest` points at in the xpkg, so a bump needs no edit here."""
    text = (REPO / PKG_FILE).read_text(encoding="utf-8")
    return re.search(r'\["latest"\]\s*=\s*\{\s*ref\s*=\s*"([^"]+)"', text).group(1)


def _run_lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    subprocess.run(
        [lua, "-", PKG_FILE], input=script, text=True, capture_output=True,
        check=True, cwd=REPO,
    )


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_verified_resource_matrix(self):
        _run_lua('''
import = function() end
dofile(arg[1])
assert(package.name == "d2" and package.xvm_enable)
assert(package.ci == nil, "ci.mirror superseded by explicit CN legs")
for _, p in ipairs({"linux", "macosx", "windows"}) do
    assert(package.xpm[p].source and package.xpm[p].source.CN, "CN leg on " .. p)
end
assert(#package.programs == 1 and package.programs[1] == "d2")
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
local expected = {
    linux = {
        "8d0431301a1c2cccb73e4895dc8144113b37fdc56d00c7666f6177b9ec90cd9a",
        "65e7b3a287fc97a49ffe3dc7762a570db978024127b1cd257f8f17f48c76f3df",
    },
    macosx = {
        "5e5411a7ccb7e16d1625a287ae462f41f9108e9c5d200e16029adabcc3406c02",
        "69dd590f9723d85013f3af23a014acd73cd86ebe3bac665fed7add1c5c457c09",
    },
    windows = {
        "cf82cb391dc88acd670efe41f468a6807b01296906f1f92ec6c9c1c6da797435",
        "d4d992af47246b3d3c893a9027c5042006ad4814bf8cf60d7e4cc2b425b070ec",
    },
}
local aliases = { x86_64 = "amd64", aarch64 = "arm64" }
local count = 0
assert(package.extensions.autoupdate.source == "https://github.com/d2lang/d2/releases")
for platform, hashes in pairs(expected) do
    local p = assert(package.xpm[platform])
    -- 0.10.0 is a published entry that never changes: its digests stay pinned
    local entry = assert(p["0.10.0"])
    local osname = platform == "macosx" and "macos" or platform
    for i, arch in ipairs(package.archs) do
        assert(entry.sha256[arch] == hashes[i], platform .. "/" .. arch)
        assert(entry.arch_alias[arch] == aliases[arch])
        local url = p.source.GLOBAL:gsub("%${version}", "0.10.0"):gsub("%${arch_alias}", aliases[arch])
        assert(url == "https://github.com/d2lang/d2/releases/download/v0.10.0/d2-v0.10.0-" .. osname .. "-" .. aliases[arch] .. ".tar.gz")
        local auto = package.extensions.autoupdate.resources.GLOBAL.url[platform][arch]
        assert(auto:gsub("%${tag}", "v0.10.0") == url)
        count = count + 1
    end
    for arch in pairs(entry.sha256) do assert(aliases[arch]) end

    -- the latest entry is derived, not pinned: well-formed, and the installer and updater agree on its URL
    local version = p.latest.ref
    local newest = assert(p[version], "latest names no entry on " .. platform)
    for _, arch in ipairs(package.archs) do
        local digest = assert(newest.sha256[arch], platform .. "/" .. arch)
        assert(#digest == 64 and digest:match("^%x+$"), platform .. "/" .. arch)
        assert(newest.arch_alias[arch] == aliases[arch])
        local url = p.source.GLOBAL:gsub("%${version}", version):gsub("%${arch_alias}", aliases[arch])
        assert(url == "https://github.com/d2lang/d2/releases/download/v" .. version .. "/d2-v" .. version
            .. "-" .. osname .. "-" .. aliases[arch] .. ".tar.gz")
        local auto = package.extensions.autoupdate.resources.GLOBAL.url[platform][arch]
        assert(auto:gsub("%${tag}", "v" .. version) == url)
    end
end
assert(count == 6)
''')

    @pytest.mark.static
    def test_payload_hooks_and_fail_closed(self):
        _run_lua('''
import = function() end
payload = assert(loadfile("libs/payload.lua"))()
dofile(arg[1])
local dir = "/xpkgs/d2/0.10.0"
for _, executable in ipairs({ "d2", "d2.exe" }) do
    local files, dirs, adds, removes = {}, {}, {}, {}
    local platform = executable == "d2.exe" and "windows" or "linux"
    local source = "/cache/d2-v0.10.0"
    pkginfo = {
        name = function() return "d2" end,
        version = function() return "0.10.0" end,
        install_dir = function() return dir end,
        install_file = function() return "/cache/d2-v0.10.0-" .. platform .. "-amd64.tar.gz" end,
    }
    os.isfile = function(p) return files[p] == true end
    os.isdir = function(p) return dirs[p] == true end
    os.tryrm = function(p)
        dirs[p] = nil
        for file in pairs(files) do
            if file:sub(1, #p + 1) == p .. "/" then files[file] = nil end
        end
    end
    os.mv = function(src, dst)
        assert(src == source and dst == dir)
        dirs[src], dirs[dst] = nil, true
        local moved = {}
        for file in pairs(files) do
            if file:sub(1, #src + 1) == src .. "/" then
                moved[dst .. file:sub(#src + 1)] = true
                files[file] = nil
            end
        end
        for file in pairs(moved) do files[file] = true end
    end
    fs = { mkdir_p = function(p) dirs[p] = true end }
    log = { info = function() end }
    xvm = {
        add = function(name, opts) adds[#adds + 1] = { name, opts } end,
        remove = function(name) removes[#removes + 1] = name end,
    }
    dirs[dir] = true
    assert(not installed(), "an empty directory is not an installed payload")
    dirs[source] = true
    local required = { "bin/" .. executable, "LICENSE.txt", "THIRD_PARTY_NOTICES.txt", "man/d2.1" }
    for _, rel in ipairs(required) do files[source .. "/" .. rel] = true end
    assert(install() and installed())
    for _, rel in ipairs(required) do
        files[dir .. "/" .. rel] = nil
        assert(not installed(), "missing payload was accepted: " .. rel)
        files[dir .. "/" .. rel] = true
    end
    assert(config() and #adds == 1 and adds[1][1] == "d2")
    assert(adds[1][2].bindir == dir .. "/bin")
    assert(uninstall() and #removes == 1 and removes[1] == "d2")

    dirs[source] = true
    files[source .. "/LICENSE.txt"] = true
    local ok, err = pcall(install)
    assert(not ok and tostring(err):find("bin/" .. executable, 1, true), "incomplete extraction must fail")
    ok = pcall(install)
    assert(not ok, "missing extraction must fail")
end
''')


class TestIndex:
    @pytest.mark.index
    def test_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_sandbox_and_system_untouched(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        src = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', src)) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\(|os\.exec\()', src)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("d2"))


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        result = subprocess.run(
            ["d2", "--version"], check=True, capture_output=True,
            text=True, timeout=10,
        )
        assert _latest_ref() in result.stdout + result.stderr

    @pytest.mark.verify
    def test_offline_svg(self, tmp_path):
        source = tmp_path / "graph.d2"
        output = tmp_path / "graph.svg"
        source.write_text("client -> server: request\n", encoding="utf-8")
        subprocess.run(
            ["d2", "--layout=dagre", str(source), str(output)],
            check=True, capture_output=True, text=True, timeout=30,
        )
        root = ET.parse(output).getroot()
        assert root.tag == "{http://www.w3.org/2000/svg}svg"
        text = "".join(root.itertext())
        assert all(label in text for label in ("client", "server", "request"))
        assert root.findall(".//{http://www.w3.org/2000/svg}path")

    @pytest.mark.verify
    def test_xvm_registration(self):
        assert_xvm_registered("d2")
