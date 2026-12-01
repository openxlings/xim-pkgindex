"""runc's official raw ELF resources and safe, unprivileged OCI operations."""
import json
import os
from pathlib import Path
import re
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
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "runc"
PKG_FILE = "pkgs/r/runc.lua"
ROOT = Path(__file__).resolve().parents[2]


def run_xlings(*args):
    binary = Path(xlings_home()) / "bin" / "xlings"
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def executable():
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in [subos] if subos else ["current", "default"]:
        shim = Path(xlings_home()) / "subos" / name / "bin" / PKG
        if shim.is_file():
            return str(shim)
    pytest.fail("Missing installed runc shim")


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_resources_and_hooks(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to evaluate the declaration"
        result = subprocess.run([lua, "-", PKG_FILE], cwd=ROOT, text=True,
                                capture_output=True, timeout=15, input=r'''
function import() end
assert(loadfile(arg[1]))()
assert(package.spec == "2" and package.name == "runc")
assert(package.repo == "https://github.com/opencontainers/runc")
assert(package.licenses[1] == "Apache-2.0")
assert(package.xpm.windows == nil and package.xpm.macosx == nil)
assert(#package.archs == 2 and package.xpm.linux.deps == nil)
local version = package.xpm.linux.latest.ref
local entry = assert(package.xpm.linux[version])
local auto = package.extensions.autoupdate
assert(auto.source == package.repo .. "/releases" and auto.resources.CN == nil)
for arch, alias in pairs({x86_64="amd64", aarch64="arm64"}) do
    assert(entry.arch_alias[arch] == alias)
    local hash = assert(entry.sha256[arch])
    assert(#hash == 64 and hash:match("^[a-f0-9]+$"))
    local expected = package.repo .. "/releases/download/v" .. version .. "/runc." .. alias
    assert(package.xpm.source:gsub("%${version}", version):gsub("%${arch_alias}", alias) == expected)
    assert(auto.resources.GLOBAL.url.linux[arch]:gsub("%${tag}", "v" .. version) == expected)
end
for arch in pairs(entry.sha256) do assert(arch == "x86_64" or arch == "aarch64") end
local present = false
payload = {
    present=function(files) assert(#files == 1 and files[1] == "runc"); return present end,
    require=function(files) assert(#files == 1 and files[1] == "runc"); assert(present) end,
}
assert(not installed())
present = true
assert(installed())
local added, removed
pkginfo = {install_dir=function() return "/payload" end, install_file=function() return "/download/runc.amd64" end}
xvm = {add=function(name, opt) added=name; assert(opt.bindir == "/payload") end,
       remove=function(name) removed=name end}
assert(config() and added == "runc")
assert(uninstall() and removed == "runc")
local file_exists, moved, chmod = true, false, false
os.isfile = function(file) assert(file == "/download/runc.amd64"); return file_exists end
os.tryrm = function(dir) assert(dir == "/payload") end
os.mkdir = function(dir) assert(dir == "/payload") end
os.mv = function(src, dst) assert(src == "/download/runc.amd64" and dst == "/payload/runc"); moved=true end
system = {exec=function(command) assert(command == 'chmod 755 "/payload/runc"'); chmod=true end}
assert(install() and moved and chmod)
file_exists = false
assert(not pcall(install))
file_exists = true
present = false
assert(not pcall(install))
''')
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_no_host_configuration(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text()
        imports = set(re.findall(r'import\("([^\"]+)"\)', source))
        assert imports == {"xim.libxpkg.pkginfo", "xim.libxpkg.system",
                           "xim.libxpkg.xvm", "xim.pkgindex.payload"}
        assert "os.getenv" not in source and "io." not in source


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in run_xlings("search", under_test(PKG), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        run_xlings("install", under_test(PKG), "--yes")
        assert Path(executable()).is_file()


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version_and_registration(self):
        result = subprocess.run([executable(), "--version"], capture_output=True,
                                text=True, timeout=15)
        assert result.returncode == 0, result.stdout + result.stderr
        version = re.search(r"runc version (\d+\.\d+\.\d+)\b", result.stdout)
        assert version, result.stdout
        if os.environ.get("XLINGS_TEST_VERSION"):
            assert version[1] == os.environ["XLINGS_TEST_VERSION"]
        assert "libseccomp:" in result.stdout and "libpathrs:" in result.stdout
        registry = Path(executable()).parent.parent / ".xlings.json"
        node = json.loads(registry.read_text(encoding="utf-8"))["workspace"][PKG]
        assert node["active"] in node["installed"]

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_generate_rootless_oci_spec(self, tmp_path):
        result = subprocess.run([executable(), "spec", "--rootless"], cwd=tmp_path,
                                capture_output=True, text=True, timeout=15)
        assert result.returncode == 0, result.stdout + result.stderr
        config = json.loads((tmp_path / "config.json").read_text())
        assert config["ociVersion"]
        assert config["root"]["path"] == "rootfs"
        assert config["process"]["args"] == ["sh"]
        namespaces = {item["type"] for item in config["linux"]["namespaces"]}
        assert {"user", "pid", "mount"} <= namespaces
        assert config["linux"]["uidMappings"] and config["linux"]["gidMappings"]
        assert not (tmp_path / "rootfs").exists()

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_seccomp_features(self):
        result = subprocess.run([executable(), "features"], capture_output=True,
                                text=True, timeout=15)
        assert result.returncode == 0, result.stdout + result.stderr
        features = json.loads(result.stdout)
        assert features["ociVersionMin"] and features["ociVersionMax"]
        assert features["linux"]["seccomp"]["enabled"] is True
