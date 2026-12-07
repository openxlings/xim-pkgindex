"""Official containerd payloads and unprivileged, daemon-free operations."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tomllib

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
from tests.lib.platform_utils import current_platform, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "containerd"
PKG_FILE = "pkgs/c/containerd.lua"
ROOT = Path(__file__).resolve().parents[2]
SUPPORTED = pytest.mark.skipif(current_platform() not in {"linux", "windows"},
                               reason="No official macOS payload")


def run_xlings(*args):
    binary = Path(xlings_home()) / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def shim_dir():
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in [subos] if subos else ["current", "default"]:
        directory = Path(xlings_home()) / "subos" / name / "bin"
        if (directory / (PKG + (".exe" if os.name == "nt" else ""))).is_file():
            return directory
    pytest.fail("Missing installed containerd shim")


def run_program(name, *args, cwd=None):
    binary = shim_dir() / (name + (".exe" if os.name == "nt" else ""))
    result = subprocess.run([str(binary), *args], cwd=cwd, capture_output=True,
                            text=True, encoding="utf-8", errors="replace", timeout=15)
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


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
    def test_official_resource_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required"
        result = subprocess.run([lua, "-", PKG_FILE], cwd=ROOT, capture_output=True,
                                text=True, timeout=15, input=r'''
function import() end
assert(loadfile(arg[1]))()
assert(package.spec == "2" and package.repo == "https://github.com/containerd/containerd")
assert(package.licenses[1] == "Apache-2.0" and package.xpm.macosx == nil)
assert(#package.archs == 2)
assert(package.xpm.linux.deps.runtime[1] == "xim:runc")
assert(package.xpm.windows.deps == nil)
local auto = package.extensions.autoupdate
assert(auto.source == package.repo .. "/releases" and auto.resources.CN == nil)
for platform, aliases in pairs({linux={x86_64="amd64", aarch64="arm64"}, windows={x86_64="amd64"}}) do
    local declaration = package.xpm[platform]
    local version = declaration.latest.ref
    local entry = assert(declaration[version])
    for arch, alias in pairs(aliases) do
        assert(entry.arch_alias[arch] == alias)
        local hash = assert(entry.sha256[arch])
        assert(#hash == 64 and hash:match("^[a-f0-9]+$"))
        local prefix = platform == "linux" and "containerd-static-" or "containerd-"
        local expected = package.repo .. "/releases/download/v" .. version .. "/" .. prefix .. version .. "-" .. platform .. "-" .. alias .. ".tar.gz"
        assert(declaration.source:gsub("%${version}", version):gsub("%${arch_alias}", alias) == expected)
        assert(auto.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v" .. version):gsub("%${version}", version) == expected)
    end
    for arch in pairs(entry.sha256) do assert(aliases[arch]) end
end
''')
        assert result.returncode == 0, result.stdout + result.stderr

    @pytest.mark.static
    @pytest.mark.parametrize("platform", ["linux", "windows"])
    def test_installed_rejects_incomplete_and_obsolete_payload(self, tmp_path, platform):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required"
        result = subprocess.run([lua, "-", PKG_FILE, str(tmp_path), platform], cwd=ROOT,
                                capture_output=True, text=True, timeout=15, input=r'''
function import() end
assert(loadfile(arg[1]))()
pkginfo = {
    install_dir = function() return arg[2] end,
    platform = function() return arg[3] end,
    version = function() return "2.4.3" end,
}
os.isfile = function(path)
    local file = io.open(path, "rb")
    if not file then return false end
    file:close()
    return true
end
payload = assert(loadfile("libs/payload.lua"))()
local suffix = arg[3] == "windows" and ".exe" or ""
local shim = arg[3] == "windows" and "containerd-shim-runhcs-v1" or "containerd-shim-runc-v2"
local files = {"containerd", "ctr", shim}
local function touch(name)
    local file = assert(io.open(arg[2] .. "/" .. name .. suffix, "wb"))
    file:write("payload")
    file:close()
end
assert(not installed())
for _, name in ipairs(files) do touch(name) end
assert(installed() == "2.4.3")
for _, name in ipairs(files) do
    assert(os.remove(arg[2] .. "/" .. name .. suffix))
    assert(not installed())
    touch(name)
end
touch("containerd-stress")
assert(not installed(), "the former stress-bearing layout must require reinstall")
assert(os.remove(arg[2] .. "/containerd-stress" .. suffix))
assert(installed() == "2.4.3")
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


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in run_xlings("search", under_test(PKG), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    @SUPPORTED
    def test_install(self):
        run_xlings("install", under_test(PKG), "--yes")
        assert shim_dir().is_dir()


class TestVerify:
    @pytest.mark.verify
    @SUPPORTED
    def test_delivered_programs(self):
        shim = "containerd-shim-runhcs-v1" if os.name == "nt" else "containerd-shim-runc-v2"
        registry = json.loads((shim_dir().parent / ".xlings.json").read_text(encoding="utf-8"))
        for name in ("containerd", "ctr", shim):
            output = run_program(name, "--version")
            assert name in output, output
            if os.environ.get("XLINGS_TEST_VERSION") and name != "containerd-shim-runhcs-v1":
                assert os.environ["XLINGS_TEST_VERSION"] in output, output
            node = registry["workspace"][name]
            assert node["active"] in node["installed"]
        stress = "containerd-stress" + (".exe" if os.name == "nt" else "")
        assert "containerd-stress" not in registry["workspace"]
        stress_shim = shim_dir() / stress
        assert not stress_shim.exists() and not stress_shim.is_symlink()
        namespace, _, version = registry["workspace"][PKG]["active"].rpartition(":")
        payload_dir = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace or 'xim'}-x-containerd" / version
        assert payload_dir.is_dir()
        assert not (payload_dir / stress).exists()

    @pytest.mark.verify
    @SUPPORTED
    def test_generate_config_without_daemon(self, tmp_path):
        config = tomllib.loads(run_program("containerd", "config", "default", cwd=tmp_path))
        assert config["version"] >= 3
        assert config["root"] and config["state"]
        assert config["plugins"]
        if os.name != "nt":
            runtimes = config["plugins"]["io.containerd.cri.v1.runtime"]["containerd"]["runtimes"]
            assert runtimes["runc"]["runtime_type"] == "io.containerd.runc.v2"
        assert not list(tmp_path.iterdir()), "Generating config must not write host configuration"

    @pytest.mark.verify
    @SUPPORTED
    def test_client_commands_without_daemon(self):
        help_text = run_program("ctr", "--help")
        assert "namespaces" in help_text and "containers" in help_text
