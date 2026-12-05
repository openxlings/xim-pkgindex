"""Kubie metadata, raw payload hooks, isolation and offline CLI verification."""
import os
from pathlib import Path
import shutil
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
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
from tests.lib.platform_utils import current_platform, under_test, xlings_home

PKG = "kubie"
PKG_FILE = "pkgs/k/kubie.lua"
VERSION = "0.28.0"
ROOT = Path(__file__).resolve().parents[2]
SUPPORTED = pytest.mark.skipif(
    current_platform() not in ("linux", "macosx"),
    reason="Upstream publishes Linux and macOS binaries only",
)


def _lua(script):
    interpreter = shutil.which("lua5.4") or shutil.which("lua")
    if not interpreter:
        pytest.skip("Lua interpreter is unavailable")
    subprocess.run(
        [interpreter, "-"], input=script, text=True, capture_output=True,
        check=True, cwd=ROOT, timeout=15,
    )


def _binary():
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        candidate = Path(xlings_home()) / "subos" / name / "bin" / PKG
        if candidate.is_file():
            assert os.access(candidate, os.X_OK), f"Not executable: {candidate}"
            return str(candidate)
    pytest.fail("kubie shim not found in the test SubOS")


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture
def isolated_env(tmp_path):
    # Even --help loads Kubie's settings first. Never read real kubeconfigs.
    env = {k: v for k, v in os.environ.items()
           if not k.startswith("KUBIE_") and k != "KUBECONFIG"}
    env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path),
               XDG_CONFIG_HOME=str(tmp_path / ".config"))
    return env


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx"}

    @pytest.mark.static
    def test_resources_and_autoupdate(self):
        _lua(r'''
function import() end
dofile("pkgs/k/kubie.lua")
local p = package
assert(p.repo == "https://github.com/kubie-org/kubie")
assert(p.licenses[1] == "Zlib")
assert(#p.archs == 2 and p.archs[1] == "x86_64" and p.archs[2] == "aarch64")
local au = p.extensions.autoupdate
assert(au.source == p.repo .. "/releases")
assert(au.resources.CN == nil)
local hashes = {
    linux = {
        x86_64 = "73c33bf140e3a6bf4cb603c371d1189f5bcce85ccc4e48fcfef9cd64642ffead",
        aarch64 = "04e85711d515d2a81998677d2cdfd6e3d8943dd050b6cd1a5d29ee837b47913e",
    },
    macosx = {
        x86_64 = "5d1ea93a84a75c955b99c2486a95a74d7be7d28825c3ecc3c951453a398a1165",
        aarch64 = "d5e757c5cc608fefb7450dd4d395aaf9fc6a52f194af220c9a1fe7ed38570960",
    },
}
for platform, expected in pairs(hashes) do
    local xpm = p.xpm[platform]
    assert(xpm.latest.ref == "0.28.0")
    local version = xpm["0.28.0"]
    assert(version.arch_alias.x86_64 == "amd64")
    assert(version.arch_alias.aarch64 == "arm64")
    for arch, digest in pairs(expected) do
        assert(version.sha256[arch] == digest)
        local resolved = xpm.source:gsub("%${version}", "0.28.0")
            :gsub("%${arch_alias}", version.arch_alias[arch])
        local updated = au.resources.GLOBAL.url[platform][arch]
            :gsub("%${tag}", "v0.28.0")
        assert(resolved == updated, platform .. "/" .. arch)
    end
    for arch in pairs(version.sha256) do assert(expected[arch]) end
end
assert(p.xpm.windows == nil)
''')

    @pytest.mark.static
    def test_hooks_assert_payload_and_register_program(self):
        _lua(r'''
local files, calls = {}, {}
local dir, source = "/store/kubie/0.28.0", "/download/kubie-linux-amd64"
function import(name)
    if name == "xim.libxpkg.pkginfo" then
        pkginfo = {name = function() return "kubie" end,
            install_dir = function() return dir end,
            install_file = function() return source end}
    elseif name == "xim.libxpkg.fs" then
        fs = {mkdir_p = function(path) assert(path == dir) end}
    elseif name == "xim.libxpkg.system" then
        system = {exec = function(cmd) calls.chmod = cmd end}
    elseif name == "xim.libxpkg.xvm" then
        xvm = {add = function(name, opts)
            assert(name == "kubie" and opts.bindir == dir); calls.add = true
        end, remove = function(name)
            assert(name == "kubie"); calls.remove = true
        end}
    elseif name == "xim.pkgindex.payload" then
        payload = dofile("libs/payload.lua")
    else
        assert(name == "xim.libxpkg.log" or name == "xim.pkgindex.winpath")
    end
end
os.isfile = function(path) return files[path] == true end
os.tryrm = function(path)
    assert(path == dir); files[dir .. "/kubie"] = nil
end
os.mv = function(src, dst)
    assert(src == source and dst == dir .. "/kubie")
    assert(files[src]); files[src] = nil; files[dst] = true
end
dofile("pkgs/k/kubie.lua")
assert(not installed())
local ok, err = pcall(install)
assert(not ok and err:find("downloaded raw executable not found", 1, true))
for _, asset in ipairs({"kubie-linux-amd64", "kubie-linux-arm64",
                       "kubie-darwin-amd64", "kubie-darwin-arm64"}) do
    files = {}; source = "/download/" .. asset; files[source] = true
    assert(install() and installed())
    assert(calls.chmod == 'chmod +x "/store/kubie/0.28.0/kubie"')
end
assert(config() and calls.add)
assert(uninstall() and calls.remove)
-- A move that reports success but leaves no payload must fail closed.
files = {[source] = true}
os.mv = function() end
ok, err = pcall(install)
assert(not ok and err:find("files missing", 1, true) and err:find("kubie", 1, true))
assert(not installed())
''')


class TestIsolation:
    @pytest.mark.isolation
    def test_api_and_system_boundaries(self):
        assert_uses_new_api(PKG_FILE)
        assert_no_exec_xvm(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        hooks = (ROOT / PKG_FILE).read_text().split('import("xim.libxpkg.fs")', 1)[1]
        assert "kubeconfig" not in hooks.lower()
        assert "os.getenv" not in hooks
        assert "os.host" not in hooks


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


@SUPPORTED
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))
        assert Path(_binary()).is_file()


@SUPPORTED
class TestVerify:
    @pytest.mark.verify
    def test_registered(self):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_version_and_help(self, isolated_env):
        binary = _binary()
        result = subprocess.run([binary, "--version"], env=isolated_env,
                                text=True, capture_output=True, check=True, timeout=15)
        assert f"kubie {VERSION}" in result.stdout
        result = subprocess.run([binary, "--help"], env=isolated_env,
                                text=True, capture_output=True, check=True, timeout=15)
        assert "lint" in result.stdout and "exec" in result.stdout

    @pytest.mark.verify
    def test_lint_offline_without_modifying_kubeconfig(self, tmp_path, isolated_env):
        kube = tmp_path / ".kube"
        kube.mkdir()
        config = kube / "config"
        original = (
            "apiVersion: v1\nkind: Config\nclusters:\n"
            "- name: fixture\n  cluster:\n    server: https://127.0.0.1:1\n"
            "- name: unused-fixture\n  cluster:\n    server: https://127.0.0.1:1\n"
            "users:\n- name: fixture-user\n  user: {}\n"
            "contexts:\n- name: fixture\n  context:\n"
            "    cluster: fixture\n    user: fixture-user\n"
            "current-context: fixture\n"
        )
        config.write_text(original)
        result = subprocess.run([_binary(), "lint"], env=isolated_env,
                                text=True, capture_output=True, check=True, timeout=15)
        assert "Cluster 'unused-fixture' has no context referencing it" in result.stdout
        assert config.read_text() == original
        assert sorted(path.name for path in kube.iterdir()) == ["config"]
