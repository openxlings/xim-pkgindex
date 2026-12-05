"""Tests for the standalone Kyverno CLI package."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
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
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xlings_client import XlingsClient
from tests.lib.xvm_client import XvmClient

PKG = "kyverno"
PKG_FILE = "pkgs/k/kyverno.lua"
REPO_ROOT = Path(__file__).resolve().parents[2]
VERSION = "1.20.0"


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", *args],
        input=script,
        text=True,
        capture_output=True,
        check=True,
        cwd=REPO_ROOT,
    ).stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields_and_spec(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)

    @pytest.mark.static
    def test_package_registration_and_program(self, meta):
        assert meta.name == PKG
        assert meta.programs == [PKG]
        assert meta.has_install and meta.has_installed
        assert meta.has_config and meta.has_uninstall
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_release_matrix_hashes_and_updater_urls(self):
        _run_lua(
            r'''
import = function() end
assert(loadfile(arg[1]))()
assert(package.spec == "2")
assert(package.licenses[1] == "Apache-2.0")
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
local expected = {
    linux = {
        x86_64 = {"https://github.com/kyverno/kyverno/releases/download/v1.20.0/kyverno-cli_v1.20.0_linux_x86_64.tar.gz", "06b8f3ca7b5626473be8fb4d343ad54ab84e317142766f72420e7d44b80942e2"},
        aarch64 = {"https://github.com/kyverno/kyverno/releases/download/v1.20.0/kyverno-cli_v1.20.0_linux_arm64.tar.gz", "7d002205369f8ebb8a5570efb6a1bfc4fa02e67ca74d6d8cf2f27783e0e54759"},
    },
    macosx = {
        x86_64 = {"https://github.com/kyverno/kyverno/releases/download/v1.20.0/kyverno-cli_v1.20.0_darwin_x86_64.tar.gz", "2e31ed3df7fda3252a74c897eb6b7b581e634e0759796b43ce0d2472d7376275"},
        aarch64 = {"https://github.com/kyverno/kyverno/releases/download/v1.20.0/kyverno-cli_v1.20.0_darwin_arm64.tar.gz", "9f7e537bdf39ff4f1819d978aec791a4dafa1cfd382f75f53baf422702452149"},
    },
    windows = {
        x86_64 = {"https://github.com/kyverno/kyverno/releases/download/v1.20.0/kyverno-cli_v1.20.0_windows_x86_64.zip", "8f90ecd540b87252eb6d43702bdf2543f7fd026043b4b28de4540338cf247725"},
        aarch64 = {"https://github.com/kyverno/kyverno/releases/download/v1.20.0/kyverno-cli_v1.20.0_windows_arm64.zip", "16ded7c9e013778974451fcb966e5e16c52c4928fb45bc08e564fdd4cb4f68b9"},
    },
}
local auto = assert(package.extensions and package.extensions.autoupdate)
assert(auto.source == "https://github.com/kyverno/kyverno/releases")
local global = assert(auto.resources and auto.resources.GLOBAL)
assert(global.required == true)
for platform, arches in pairs(expected) do
    local xpm = assert(package.xpm[platform], "missing platform " .. platform)
    assert(xpm.latest and xpm.latest.ref == "1.20.0", "wrong latest for " .. platform)
    local release = assert(xpm["1.20.0"])
    local update_urls = assert(global.url[platform])
    for arch, values in pairs(arches) do
        local resource = assert(release[arch], "missing " .. platform .. "/" .. arch)
        assert(resource.url == values[1], "wrong release URL for " .. platform .. "/" .. arch)
        assert(resource.sha256 == values[2], "wrong checksum for " .. platform .. "/" .. arch)
        assert(#resource.sha256 == 64 and resource.sha256:match("^%x+$"))
        local template = assert(update_urls[arch], "missing updater URL for " .. platform .. "/" .. arch)
        assert(template:find("${tag}", 1, true), "updater URL must track the release tag")
        assert(template:gsub("%${tag}", "v1.20.0") == resource.url,
               "updater and installed resource URLs differ for " .. platform .. "/" .. arch)
    end
    for arch in pairs(release) do
        assert(arches[arch], "unexpected architecture " .. platform .. "/" .. arch)
    end
end
''',
            PKG_FILE,
        )

    @pytest.mark.static
    def test_install_hooks_handle_flat_posix_and_windows_archives(self):
        _run_lua(
            r'''
import = function() end
winpath = assert(loadfile("libs/winpath.lua"))()
local files, dirs, execs, adds, removes = {}, {}, {}, {}, {}
local host, env = "linux", {}
pkginfo = {
    name = function() return "kyverno" end,
    version = function() return "1.20.0" end,
    install_file = function() return "/cache/kyverno-cli_v1.20.0_linux_x86_64.tar.gz" end,
    install_dir = function() return "/xpkgs/kyverno/1.20.0" end,
}
os.host = function() return host end
os.getenv = function(key) return env[key] end
os.isfile = function(path) return files[path] == true end
os.isdir = function(path) return dirs[path] == true end
os.tryrm = function(dir)
    dirs[dir] = nil
    for path in pairs(files) do
        if path:sub(1, #dir + 1) == dir .. "/" then files[path] = nil end
    end
end
os.mv = function(src, dst)
    files[src] = nil
    files[dst] = true
end
fs = { mkdir_p = function(dir) dirs[dir] = true end }
log = { info = function() end }
system = {
    exec = function(command)
        execs[#execs + 1] = command
        if command:match("^tar %-xzf") then
            files["/xpkgs/kyverno/1.20.0/kyverno"] = true
        end
    end,
}
xvm = {
    add = function(name, opts) adds[#adds + 1] = {name, opts} end,
    remove = function(name) removes[#removes + 1] = name end,
}
payload = assert(loadfile("libs/payload.lua"))()
assert(loadfile(arg[1]))()

files["/cache/kyverno-cli_v1.20.0_linux_x86_64.tar.gz"] = true
assert(not installed())
assert(install())
assert(installed())
assert(#execs == 2 and execs[1] == 'tar -xzf "/cache/kyverno-cli_v1.20.0_linux_x86_64.tar.gz" -C "/xpkgs/kyverno/1.20.0"')
assert(config())
assert(#adds == 1 and adds[1][1] == "kyverno" and adds[1][2].bindir == "/xpkgs/kyverno/1.20.0")
assert(uninstall())
assert(#removes == 1 and removes[1] == "kyverno")
files["/xpkgs/kyverno/1.20.0/kyverno"] = nil
assert(not installed(), "installed() accepted a missing POSIX executable")
files["/cache/kyverno-cli_v1.20.0_linux_x86_64.tar.gz"] = nil
assert(not pcall(install), "install() must fail if neither archive nor extracted executable exists")

files, dirs, execs, adds, removes = {}, {}, {}, {}, {}
host, env = "windows", {OS = "Windows_NT", SystemRoot = "C:\\Windows"}
pkginfo = {
    name = function() return "kyverno" end,
    version = function() return "1.20.0" end,
    install_file = function() return "C:/cache/kyverno-cli_v1.20.0_windows_x86_64.zip" end,
    install_dir = function() return "C:/xpkgs/kyverno/1.20.0" end,
}
system = {
    exec = function(command)
        execs[#execs + 1] = command
        assert(command:find("System32\\tar.exe", 1, true))
        assert(command:find("kyverno-cli_v1.20.0_windows_x86_64.zip", 1, true))
        files["C:/xpkgs/kyverno/1.20.0/kyverno.exe"] = true
    end,
}
files["C:/cache/kyverno-cli_v1.20.0_windows_x86_64.zip"] = true
assert(not installed())
assert(install())
assert(installed())
assert(#execs == 1, "Windows ZIP should use the shared System32 tar extraction")
assert(config())
assert(#adds == 1 and adds[1][1] == "kyverno" and adds[1][2].bindir == "C:/xpkgs/kyverno/1.20.0")
assert(uninstall())
assert(#removes == 1 and removes[1] == "kyverno")
files["C:/xpkgs/kyverno/1.20.0/kyverno.exe"] = nil
assert(not installed(), "installed() accepted a missing Windows executable")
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
    def test_no_shell_or_path_changes(self):
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_host_package_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api_only(self):
        assert_uses_new_api(PKG_FILE)
        source = (REPO_ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.fs",
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.system",
            "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', source)


class TestLifecycle:
    @pytest.mark.lifecycle
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_install_offline_policy_apply_and_remove(self, tmp_path, monkeypatch):
        home = Path(xlings_home())
        subos = os.environ.get("XLINGS_TEST_SUBOS")
        if not subos:
            subos = "current" if (home / "subos" / "current" / ".xlings.json").is_file() else "default"
            monkeypatch.setenv("XLINGS_TEST_SUBOS", subos)

        package = under_test(PKG)
        ok, output = XlingsClient.install(package, timeout=300)
        assert ok, output
        shim = home / "subos" / subos / "bin" / "kyverno"
        try:
            assert shim.is_file(), f"Missing xvm shim: {shim}"
            assert XvmClient.is_registered("kyverno")

            version = subprocess.run(
                [str(shim), "version"], capture_output=True, text=True, timeout=30,
            )
            assert version.returncode == 0, version.stdout + version.stderr
            assert "Version: v" + VERSION in version.stdout

            policy = tmp_path / "policy.yaml"
            policy.write_text(
                """apiVersion: policies.kyverno.io/v1
kind: ValidatingPolicy
metadata:
  name: check-labels
spec:
  validationActions:
    - Deny
  matchConstraints:
    resourceRules:
      - apiGroups: ['']
        apiVersions: [v1]
        operations: [CREATE, UPDATE]
        resources: [pods]
  validations:
    - message: label 'environment' is required
      expression: \"'environment' in object.metadata.?labels.orValue([])\"
""",
                encoding="utf-8",
            )
            resource = tmp_path / "pod.yaml"
            resource.write_text(
                """apiVersion: v1
kind: Pod
metadata:
  name: demo
  labels:
    environment: test
spec:
  containers:
    - name: demo
      image: busybox:1.36
""",
                encoding="utf-8",
            )
            applied = subprocess.run(
                [str(shim), "apply", str(policy), "--resource", str(resource)],
                capture_output=True, text=True, timeout=60,
                cwd=tmp_path,
            )
            assert applied.returncode == 0, applied.stdout + applied.stderr
            assert "pass: 1" in applied.stdout and "fail: 0" in applied.stdout
        finally:
            removed, remove_output = XlingsClient.remove(package)
            assert removed, remove_output
            assert not XvmClient.is_registered("kyverno")
            assert not shim.exists(), f"xvm shim remained after uninstall: {shim}"
