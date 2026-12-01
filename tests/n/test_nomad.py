"""Static, isolation, index, and lifecycle coverage for Nomad."""
import re
import shutil
import subprocess

import pytest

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
)
from tests.lib.platform_utils import skip_if_not
from tests.lib.xpkg_parser import parse_xpkg

PKG = "nomad"
PKG_FILE = "pkgs/n/nomad.lua"
VERSION = "2.1.1"
SHA256 = {
    "linux": {
        "x86_64": "073084f7690fdaea756ff1eff8b669b25c3a6c17778f19ae0c47606973ed3f39",
        "aarch64": "ed7222af2f9b924262a8c4e053688ad9e7a7c82fa9485d6d147261072b3b8d50",
    },
    "macosx": {
        "x86_64": "c63035fb9d8fa760189a664d7e25a1083d6f5dcf520060b454ace263f779ef0e",
        "aarch64": "5aa9e30a8649608b790daad92177a40e7ca0109b03205a587ede9850811d1a77",
    },
    "windows": {
        "x86_64": "b15fabb13a86a270b6e673ef93dd47e368463d516b958fea86d571227b27d8f2",
    },
}
ARCH_ALIASES = {
    "linux": {"x86_64": "amd64", "aarch64": "arm64"},
    "macosx": {"x86_64": "amd64", "aarch64": "arm64"},
    "windows": {"x86_64": "amd64"},
}


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", *args], input=script, text=True, capture_output=True, check=True
    ).stdout


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert meta.name == PKG
        assert meta.spec == "2"
        assert meta.pkg_type == "package"
        assert meta.programs == [PKG]
        assert meta.has_xvm_enable
        assert set(meta.platforms) == set(SHA256)
        arches = re.search(r"\barchs\s*=\s*\{([^}]+)\}", meta.raw_content)
        assert arches
        assert set(re.findall(r'"([^\"]+)"', arches.group(1))) == {"x86_64", "aarch64"}

    @pytest.mark.static
    def test_recommended_metadata(self, meta):
        for field in ("homepage", "repo", "docs", "status", "licenses", "categories", "keywords"):
            assert re.search(rf"\b{field}\s*=\s*(?:\{{|\"[^\"]+\")", meta.raw_content)

    @pytest.mark.static
    def test_release_urls_aliases_and_hashes(self, meta):
        raw = meta.raw_content
        assert "[\"latest\"] = { ref = \"2.1.1\" }" in raw
        for platform, arch_hashes in SHA256.items():
            assert raw.count(f"{platform} = {{") == 1
            source = {
                "linux": "https://releases.hashicorp.com/nomad/${version}/nomad_${version}_linux_${arch_alias}.zip",
                "macosx": "https://releases.hashicorp.com/nomad/${version}/nomad_${version}_darwin_${arch_alias}.zip",
                "windows": "https://releases.hashicorp.com/nomad/${version}/nomad_${version}_windows_${arch_alias}.zip",
            }[platform]
            assert f'source = "{source}"' in raw
            for arch, checksum in arch_hashes.items():
                assert f'{arch} = "{ARCH_ALIASES[platform][arch]}"' in raw
                assert f'{arch} = "{checksum}"' in raw
                assert len(checksum) == 64 and re.fullmatch(r"[0-9a-f]{64}", checksum)
        linux = raw.split("linux = {", 1)[1].split("macosx = {", 1)[0]
        assert 'deps = {"xim:glibc@>=2.17"}' in linux
        assert "XLINGS_RES" not in raw
        # HashiCorp's binaries live on their release CDN, not as GitHub release assets.
        assert "extensions =" not in raw

    @pytest.mark.static
    def test_archive_layout_and_hook_assertions(self, meta):
        install = meta.raw_content.split("function install()", 1)[1].split("\nend", 1)[0]
        installed = meta.raw_content.split("function installed()", 1)[1].split("\nend", 1)[0]
        assert "pkginfo.install_file()" in install
        assert "pkginfo.install_dir()" in install
        assert 'normalized:match("_windows_")' in install
        assert 'parent .. "/" .. exe' in install
        assert 'os.mv(source, dir .. "/" .. file)' in install
        assert "payload.unpack{}" in install
        assert "payload.require(required)" in install
        assert "payload.present(required_files)" in installed
        assert "payload.present(windows_files)" in installed
        assert "unzip" not in install
        for filename in ("nomad", "nomad.exe", "LICENSE.txt"):
            assert f'"{filename}"' in meta.raw_content

    @pytest.mark.static
    def test_xvm_registration_and_removal(self, meta):
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert 'xvm.add("nomad", { bindir = pkginfo.install_dir() })' in meta.raw_content
        assert 'xvm.remove("nomad")' in meta.raw_content

    @pytest.mark.static
    def test_linux_sibling_and_windows_helper_hooks(self):
        _run_lua(
            r'''
import = function() end
dofile(arg[1])
local files, adds, removes = {}, {}, {}
local archive = "/cache/nomad_2.1.1_linux_amd64.zip"
local dir = "/xpkgs/nomad/2.1.1"
files[archive] = true
files["/cache/nomad"] = true
files["/cache/LICENSE.txt"] = true
pkginfo = {
    install_file = function() return archive end,
    install_dir = function() return dir end,
}
os.isfile = function(p) return files[p] == true end
os.tryrm = function(p)
    for file in pairs(files) do
        if file:sub(1, #p + 1) == p .. "/" then files[file] = nil end
    end
end
os.mv = function(source, dest)
    assert(files[source], "missing staged payload " .. source)
    files[dest] = true
    files[source] = nil
end
fs = { mkdir_p = function() end }
payload = {
    present = function(wanted)
        for _, name in ipairs(wanted) do
            if not files[dir .. "/" .. name] then return false end
        end
        return true
    end,
    require = function(wanted)
        assert(payload.present(wanted))
        return true
    end,
    unpack = function()
        files[dir .. "/nomad.exe"] = true
        files[dir .. "/LICENSE.txt"] = true
    end,
}
xvm = {
    add = function(name, opts) table.insert(adds, {name, opts}) end,
    remove = function(name) table.insert(removes, name) end,
}
assert(not installed())
assert(install())
assert(installed())
assert(files[dir .. "/nomad"] and files[dir .. "/LICENSE.txt"])
assert(config() and #adds == 1 and adds[1][1] == "nomad")
assert(adds[1][2].bindir == dir)
assert(uninstall() and removes[1] == "nomad")

archive = "/cache/nomad_2.1.1_windows_amd64.zip"
files[archive] = true
assert(install())
assert(installed())
assert(files[dir .. "/nomad.exe"] and files[dir .. "/LICENSE.txt"])
''',
            PKG_FILE,
        )


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize(
        "check",
        [
            assert_no_exec_xvm,
            assert_no_bashrc_modification,
            assert_no_direct_path_modification,
            assert_no_direct_pkg_manager,
            assert_uses_new_api,
        ],
    )
    def test_isolation_compliance(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_runtime_boundary(self, meta):
        assert set(meta.imports) == {
            "xim.libxpkg.fs",
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.(?:host|arch|curdir|exists)\(|raise\(|try\s*\{)", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(PKG, timeout=900)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version(self):
        assert_command_output("nomad version", contains=f"Nomad v{VERSION}")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_registration(self):
        assert_xvm_registered(PKG)
