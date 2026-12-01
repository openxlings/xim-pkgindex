"""Kubeshark CLI resources, isolated hooks, and offline functionality."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_platform_supported,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/k/kubeshark.lua"
VERSION = "53.6.0"
ROOT = Path(__file__).resolve().parents[2]


def _lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", PKG_FILE], input=script, text=True,
        capture_output=True, check=True, cwd=ROOT,
    ).stdout


def _binary():
    suffix = ".exe" if os.name == "nt" else ""
    for subos in ("current", "default"):
        candidate = Path(xlings_home()) / "subos" / subos / "bin" / ("kubeshark" + suffix)
        if candidate.is_file():
            return str(candidate)
    raise AssertionError("Kubeshark shim is missing from the isolated xlings home")


@pytest.fixture
def offline(tmp_path):
    home = tmp_path / "home"
    home.mkdir()
    kubeconfig = home / "kubeconfig"
    kubeconfig.write_text("kubeshark-test-sentinel\n", encoding="utf-8")
    env = {key: value for key, value in os.environ.items()
           if not key.startswith(("XLINGS_", "XVM_", "XIM_"))}
    env.update(HOME=str(home), USERPROFILE=str(home), XLINGS_HOME=xlings_home(),
               XDG_CONFIG_HOME=str(home / "config"), XDG_CACHE_HOME=str(home / "cache"),
               XDG_DATA_HOME=str(home / "data"), KUBECONFIG=str(kubeconfig),
               KUBESHARK_DISABLE_VERSION_CHECK="1")

    def run(*args):
        proc = subprocess.run([_binary(), *args], env=env, cwd=tmp_path,
                              capture_output=True, text=True, timeout=20)
        assert proc.returncode == 0, proc.stdout + proc.stderr
        assert kubeconfig.read_text(encoding="utf-8") == "kubeshark-test-sentinel\n"
        return proc

    return run, tmp_path, home


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.programs == ["kubeshark"]
        for platform in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, platform)

    @pytest.mark.static
    def test_complete_official_resource_matrix(self):
        _lua(r'''
function import() end
assert(loadfile(arg[1]))()
local au = assert(package.extensions.autoupdate)
assert(au.source == "https://github.com/kubeshark/kubeshark/releases")
assert(au.resources.GLOBAL.required == true and not au.resources.CN)
local expected = {
    linux = {x86_64 = "linux_amd64", aarch64 = "linux_arm64"},
    macosx = {x86_64 = "darwin_amd64", aarch64 = "darwin_arm64"},
    windows = {x86_64 = ".exe"},
}
local count = 0
for platform, arches in pairs(expected) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "53.6.0" and not p.deps)
    local entry = assert(p[p.latest.ref])
    for arch, asset in pairs(arches) do
        local sha = assert(entry.sha256[arch])
        assert(#sha == 64 and sha:match("^[0-9a-f]+$"))
        local filename = "kubeshark" .. (platform == "windows" and asset or "_" .. asset)
        local expected_url = "https://github.com/kubeshark/kubeshark/releases/download/v53.6.0/" .. filename
        local resolved = p.source.GLOBAL:gsub("%${version}", p.latest.ref)
        if entry.arch_alias then
            resolved = resolved:gsub("%${arch_alias}", entry.arch_alias[arch])
        end
        assert(resolved == expected_url, resolved)
        local auto = assert(au.resources.GLOBAL.url[platform][arch])
        assert(auto:gsub("%${tag}", "v53.6.0") == expected_url)
        count = count + 1
    end
    for arch in pairs(entry.sha256) do assert(arches[arch], "unsupported arch: " .. arch) end
    for arch in pairs(au.resources.GLOBAL.url[platform]) do assert(arches[arch]) end
end
assert(count == 5)
assert(not package.xpm.windows["53.6.0"].sha256.aarch64)
''')

    @pytest.mark.static
    def test_hooks_land_only_cli_and_fail_closed(self):
        _lua(r'''
local files, execs, calls = {}, {}, {}
local source, dir, drop_move
pkginfo = {
    install_file = function() return source end,
    install_dir = function() return dir end,
    name = function() return "kubeshark" end,
}
fs = {mkdir_p = function() end}
system = {exec = function(cmd) execs[#execs + 1] = cmd end}
xvm = {
    add = function(name, opt) calls[#calls + 1] = {"add", name, opt} end,
    remove = function(name) calls[#calls + 1] = {"remove", name} end,
}
function import(name)
    if name == "xim.pkgindex.payload" then
        payload = assert(loadfile("libs/payload.lua"))()
    else
        assert(name:match("^xim%.libxpkg%.") or name == "xim.pkgindex.winpath", name)
    end
end
os.getenv = function() return nil end
os.isfile = function(p) return files[p] == true end
os.mv = function(src, dst)
    assert(files[src], "missing input")
    files[src] = nil
    if not drop_move then files[dst] = true end
end
assert(loadfile(arg[1]))()
for _, case in ipairs({
    {"/tmp/windows-folder/kubeshark_linux_amd64", "/store/linux", "kubeshark"},
    {"/tmp/kubeshark_darwin_arm64", "/store/macos", "kubeshark"},
    {"C:\\download\\kubeshark.exe", "C:\\store", "kubeshark.exe"},
}) do
    files, execs, calls = {}, {}, {}
    source, dir = case[1], case[2]
    assert(not installed())
    files[source] = true
    assert(install() and installed())
    assert(files[dir .. "/" .. case[3]] and not files[source])
    local count = 0
    for _ in pairs(files) do count = count + 1 end
    assert(count == 1, "installation created something other than the CLI")
    if case[3] == "kubeshark.exe" then
        assert(#execs == 0, "Windows must not run chmod")
    else
        assert(#execs == 1 and execs[1] == 'chmod +x "' .. dir .. '/kubeshark"')
    end
    assert(config())
    assert(#execs <= 1, "config must not invoke deployment or shell commands")
    assert(calls[1][1] == "add" and calls[1][2] == "kubeshark" and calls[1][3].bindir == dir)
    assert(uninstall())
    assert(calls[2][1] == "remove" and calls[2][2] == "kubeshark")
    files[dir .. "/" .. case[3]] = nil
    assert(not installed())
end
source, dir, files = "/download/kubeshark_linux_amd64", "/store/test", {}
local ok, err = pcall(install)
assert(not ok and tostring(err):find(source, 1, true))
files[source], drop_move = true, true
ok, err = pcall(install)
assert(not ok and tostring(err):find("kubeshark", 1, true), "missing output must fail")
''')


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_boundaries(self):
        for assertion in (
            assert_no_exec_xvm, assert_no_bashrc_modification,
            assert_no_direct_path_modification, assert_no_direct_pkg_manager,
            assert_uses_new_api,
        ):
            assertion(PKG_FILE)
        src = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        imports = re.findall(r'import\("([^"]+)"\)', src)
        assert all(name.startswith("xim.libxpkg.") or name == "xim.pkgindex.payload"
                   for name in imports)
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', src)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("kubeshark", VERSION), timeout=300)
        assert Path(_binary()).is_file()


class TestVerify:
    @pytest.mark.verify
    def test_version_and_help(self, offline):
        run, _, home = offline
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert run("version").stdout.strip() == "v" + expected
        help_text = run("--help").stdout
        assert "kubeshark [command]" in help_text
        assert "config" in help_text and "tap" in help_text
        assert not (home / ".kubeshark" / "config.yaml").exists()

    @pytest.mark.verify
    def test_print_and_generate_config_without_cluster(self, offline):
        run, folder, home = offline
        config_path = folder / "generated.yaml"
        printed = run("config", "--config-path", str(config_path)).stdout
        assert "tap:" in printed and "scripting:" in printed
        assert "registry: docker.io/kubeshark" in printed
        assert not config_path.exists(), "config without -r must only print"
        run("config", "-r", "--config-path", str(config_path))
        generated = config_path.read_text(encoding="utf-8")
        assert "tap:" in generated and "scripting:" in generated
        assert "registry: docker.io/kubeshark" in generated
        assert not (home / ".kubeshark" / "config.yaml").exists()
